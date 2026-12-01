# frozen_string_literal: true

module BetterTogether
  module Billing
    module Orders
      # Places an order: a draft with its line items, the purchasables held, then waiting for payment.
      #
      # Everything happens in one transaction, so a refusal part-way leaves nothing behind (and
      # nothing held). It refuses what could not be sold: no line items, a purchasable that is not
      # for sale or belongs to another platform or seller, or line items in different currencies.
      #
      # It also refuses until the purchase agreements are in order: every agreement that applies
      # must exist, be in force, and have been accepted by the `signer` (the buyer unless told
      # otherwise) as it reads now. The acceptance is copied onto the order as its evidence. This
      # is checked here, on the server, whatever the screens did.
      #
      # A method outside a vendor (cash, a cheque, an e-transfer) must also be switched on for the
      # seller and allowed for this kind of purchase and currency; then the order opens a payment
      # waiting for the seller to say the money arrived (see OfflinePayments::Open). Store credit is spent
      # in the same transaction and pays the whole order or the order is refused (see Credit::PayOrder).
      #
      #   Orders::Place.call(platform:, buyer:, purpose: 'one_time', payment_method: 'cash',
      #                      line_items: [{ purchasable: plan }])
      class Place # rubocop:disable Metrics/ClassLength
        class Refused < StandardError; end

        # The agreements are not in order; `gate` says what is missing or not in force.
        class AgreementsRequired < Refused
          attr_reader :gate

          def initialize(gate)
            @gate = gate
            super('the purchase agreements have not been accepted')
          end
        end

        # The buyer already has this subscription, or an order for it still waiting for payment; `existing` is that term or order.
        class AlreadySubscribed < Refused
          attr_reader :existing

          def initialize(existing)
            @existing = existing
            super('the buyer already has a subscription to that plan')
          end
        end

        def self.call(...) = new(...).call

        # `billing_address:` is the buyer's Address; the order keeps a snapshot of it and, without a `tax_address`, is taxed for its place.
        # `tax_address` is where the buyer is: `country_iso:` and `region_code:`, or a `settlement:`, which brings its state and
        # country and finds municipal tax too. Without it tax is worked out for the registrant's own place.
        # Tax is added only when the seller (or else the platform) is registered to collect it (see Tax::Calculator).
        # `details` are extra order attributes to keep (`buyer_email:`, `billing_address:` typed in at a walk-up sale; see OfflinePayments::WalkUp).
        # `line_items` are hashes with `purchasable:`, an optional `quantity:` and an optional `unit_amount_cents:` (the price a
        # subscriber was sold at, when it differs from the plan's today). A renewal (`renewal: true`) may be for a
        # purchasable that is no longer for sale, and holds the order until `expires_at` instead of for a number of hours.
        def initialize(platform:, buyer:, purpose:, line_items:, payment_method: nil, signer: nil, seller: nil, # rubocop:disable Metrics/ParameterLists, Metrics/MethodLength, Metrics/AbcSize
                       on_behalf_of: nil, subject: nil, hold_hours: nil, seller_assisted: false, expires_at: nil, renewal: false,
                       payments: nil, renewal_payment_method: nil, tax_address: nil, billing_address: nil, details: {})
          @platform = platform
          @buyer = buyer
          @signer = signer || buyer
          @payment_method = payment_method
          @purpose = purpose.to_s
          @line_items = Array(line_items).map { |line_item| first_term_priced(bought_through_its_price(line_item), renewal) }
          @seller = seller
          @on_behalf_of = on_behalf_of
          @subject = subject
          @hold_hours = hold_hours
          @seller_assisted = seller_assisted
          @expires_at = expires_at
          @renewal = renewal
          @requested_parts = payments
          @renewal_payment_method = renewal_payment_method.presence
          @billing_address = billing_address
          @tax_address = tax_address.to_h.symbolize_keys
          @details = details.compact_blank
        end

        def call
          check_lines!
          raise AgreementsRequired, gate unless gate.satisfied?

          Order.transaction do
            one_subscription_per_plan!
            open_for_payment(record_acceptances(build_order.tap(&:save!)))
          end
        rescue ActiveRecord::RecordInvalid => e
          raise Refused, e.record.errors.full_messages.to_sentence
        end

        private

        # A product is bought through its price: naming a plan or a product in a line buys the price it is sold at today.
        def bought_through_its_price(line_item)
          purchasable = line_item.fetch(:purchasable)
          return line_item unless purchasable.is_a?(Product)

          price = purchasable.current_price or raise Refused, 'that is not for sale'
          line_item.merge(purchasable: price)
        end

        # A date-based term joined part way through is sold at a share of the price (or the full price, as the steward chose). The
        # amount is worked out here on the server, whatever the screen showed: one sent in that differs is refused. A renewal is at
        # the full price its subscriber was sold at and is left alone.
        def first_term_priced(line_item, renewal)
          price = line_item.fetch(:purchasable)
          return line_item if renewal || !price.is_a?(Price) || !price.fixed_date?

          rolled = rolled_over_choice?(price, line_item)
          amount = price.first_term_amount_cents(rolled:)
          if line_item[:unit_amount_cents] && line_item[:unit_amount_cents] != amount
            raise Refused,
                  'that amount is not what the term costs today'
          end

          line_item.merge(unit_amount_cents: amount, rolled_over: rolled)
        end

        # Whether the buyer takes a roll-over: only when the price offers one now, and taken unless the line says otherwise.
        def rolled_over_choice?(price, line_item) = price.rollover_offered? && line_item.fetch(:rolled_over, true) ? true : false

        attr_reader :platform, :buyer, :signer, :payment_method, :purpose, :line_items, :seller, :on_behalf_of, :subject,
                    :seller_assisted, :renewal

        def gate
          @gate ||= Checkout::AgreementGate.new(platform:, purpose:, signer:, seller:, purchasables:,
                                                payment_method: parts.any? ? parts.methods_named : payment_method)
        end

        # The signer's acceptances are copied onto the order, so what applied to this purchase is
        # kept even if the agreements change or are accepted again later.
        def record_acceptances(order)
          gate.agreements.each { |agreement| OrderAgreementAcceptance.record!(order:, agreement:, signer:, on_behalf_of:) }
          order
        end

        def open_for_payment(order)
          reserve(order)
          order.update!(status: 'awaiting_payment', placed_at: Time.current, expires_at: @expires_at || hold_hours.hours.from_now)
          Settle.call(order) if order.total_cents.zero?
          open_payments(order)
          Notifications.deliver('order_placed', subject: order)
          order
        end

        def open_payments(order)
          return parts.open(order, seller_assisted:) if parts.any?

          OpenPayment.call(order:, choice: payment_choice, seller_assisted:)
        rescue AddPayment::Refused => e
          raise Refused, e.message
        end

        # The seller's own hold time for a method outside a vendor, else the default.
        def hold_hours = @hold_hours || parts.hold_hours || payment_choice.offline_setting&.hold_hours || Order::DEFAULT_HOLD_HOURS

        # Several ways of paying, asked for together (see PaymentParts).
        def parts
          @parts ||= PaymentParts.new(@requested_parts, platform:, seller:, purpose:, currency: order_currency, line_items:,
                                                        additional_tax_cents: tax.additional_cents)
        end

        def payment_choice = @payment_choice ||= PaymentChoice.new(platform:, seller:, name: payment_method, purpose:, currency: order_currency)

        def check_lines!
          raise Refused, "that is not a kind of purchase: #{purpose}" unless Order::PURPOSES.include?(purpose)
          raise Refused, 'an order needs at least one line' if line_items.empty?

          check_purchasables!
          check_requirements!
          check_payment_methods!
          check_authority!
        end

        # Paying for a person (a gift) is open to any buyer. Buying for a community or any other owner needs a steward or
        # someone who manages that community, unless a term or sale already settled who the beneficiary is.
        def check_authority!
          return if authority_not_needed? || buyer.permitted_to?(:manage_platform, platform) || manages_beneficiary?

          raise Refused, 'the buyer may not purchase on behalf of that person or community'
        end

        def authority_not_needed?
          on_behalf_of.nil? || on_behalf_of == buyer || on_behalf_of.is_a?(BetterTogether::Person) ||
            seller_assisted || renewal || subject.present?
        end

        def manages_beneficiary?
          on_behalf_of.is_a?(BetterTogether::Community) && buyer.permitted_to?('update_community', on_behalf_of)
        end

        def check_payment_methods!
          problem = parts.any? ? parts.problem : payment_choice.problem
          raise Refused, problem if problem
          raise Refused, 'that is not a way of paying to renew by' unless renewal_method_usable?
        end

        # What a subscription renews by must be a method Community Engine settles itself, switched on for subscriptions.
        def renewal_method_usable?
          return true if @renewal_payment_method.blank?

          Billing.local_method?(@renewal_payment_method) && PaymentChoice.new(platform:, seller:, name: @renewal_payment_method, purpose:,
                                                                              currency: order_currency).problem.nil?
        end

        # A purchasable with purchase requirements is sold only to someone who holds a prerequisite or has one in this order.
        # A renewal and a steward's walk-up sale are exempt: the first continues what was already bought, the second is the
        # steward's own call.
        def check_requirements!
          return if renewal || seller_assisted

          purchasables.each do |purchasable|
            result = PurchaseRequirements::Evaluate.call(dependent: purchasable, person: buyer, in_order: purchasables - [purchasable])
            raise Refused, result.reason unless result.met?
          end
        end

        # A person keeps one subscription per plan. The check runs inside the placing transaction, behind a lock per person and
        # plan, so two requests sent together cannot both pass it.
        def one_subscription_per_plan!
          return if renewal || purpose != 'subscription'

          subscribed_plans.each do |plan|
            Order.connection.execute("SELECT pg_advisory_xact_lock(#{advisory_key(plan)})")
            existing = Subscriptions::Existing.call(platform:, person: recipient, plan:)
            raise AlreadySubscribed, existing if existing
          end
        end

        def subscribed_plans
          purchasables.filter_map { |purchasable| purchasable.product if purchasable.respond_to?(:recurring?) && purchasable.recurring? }
        end

        # Who the subscription would be for: the person named, else the buyer. Buying one for someone else is not built yet.
        def recipient = on_behalf_of.is_a?(BetterTogether::Person) ? on_behalf_of : buyer

        def advisory_key(plan) = Zlib.crc32("#{recipient.id}:#{plan.id}")

        def check_purchasables!
          problem = LineItemProblem.new(platform:, seller:, renewal:).for(purchasables)
          raise Refused, problem if problem
        end

        # The tax on this purchase, worked out once from the same amounts the order is built from.
        def tax
          @tax ||= Tax::Calculator.for_lines(line_items, platform:, seller:, country_iso: place_of_tax[:country_iso],
                                                         region_code: place_of_tax[:region_code], settlement: place_of_tax[:settlement])
        end

        # Where the buyer is: a `tax_address` given outright, else the billing address's place.
        def place_of_tax = @place_of_tax ||= @tax_address.presence || address_snapshot.tax_address

        def order_currency = purchasables.first&.purchasable_currency

        def purchasables = @purchasables ||= line_items.map { |line_item| line_item.fetch(:purchasable) }

        def build_order
          order = platform.billing_orders.build(order_attributes)
          line_items.each_with_index do |line_item, index|
            built = order.line_items.build(line_item_attributes(line_item, index))
            built.snapshot_translations(:description) { |locale| built.purchasable.purchasable_description_in(locale) }
          end
          ApplyTax.call(order, tax)
        end

        def address_snapshot = @address_snapshot ||= BillingAddressSnapshot.new(@billing_address)

        # A billing address chosen at checkout is kept as a snapshot and by its id; `details` (a walk-up's) may replace it.
        def address_attributes
          return {} unless @billing_address

          { billing_address: address_snapshot.to_h, billing_address_id: @billing_address.id }
        end

        def order_attributes
          { buyer:, purpose:, seller:, on_behalf_of:, subject:, status: 'draft', renewal_payment_method: @renewal_payment_method,
            **address_attributes, **@details, currency: purchasables.first.purchasable_currency }
        end

        def line_item_attributes(line_item, index)
          purchasable = line_item.fetch(:purchasable)
          { platform_id: platform.id, position: index, purchasable:, quantity: line_item.fetch(:quantity, 1),
            currency: purchasable.purchasable_currency,
            unit_amount_cents: line_item.fetch(:unit_amount_cents, purchasable.purchasable_amount_cents),
            rolled_over: line_item.fetch(:rolled_over, false) }
        end

        # Holds each purchasable for the order. If one refuses, the transaction rolls back and
        # whatever was held before it is released with it.
        def reserve(order)
          order.line_items.each { |line_item| line_item.purchasable.reserve!(quantity: line_item.quantity) }
        rescue StandardError => e
          raise Refused, e.message
        end
      end
    end
  end
end
