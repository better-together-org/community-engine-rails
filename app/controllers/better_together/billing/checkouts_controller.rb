# frozen_string_literal: true

module BetterTogether
  module Billing
    # A person buys a plan: choose how to pay, read and accept the agreements that apply, then
    # place the order. It lands on the order, waiting for payment.
    #
    # The agreements come first and are enforced here and again when the order is placed, so
    # nothing the screen does can skip them. If the platform's purchase agreements are missing or
    # still drafts the page says it cannot be completed yet and offers no way to accept.
    class CheckoutsController < ApplicationController # rubocop:disable Metrics/ClassLength
      include OwnerScoped
      include CheckoutTaxPreview

      # The most of one price a buyer may order at once.
      MAX_QUANTITY = 99

      before_action :set_plan
      before_action :set_add_ons
      before_action :set_choices
      after_action :verify_authorized

      def new
        authorize BetterTogether::Billing::Order, :checkout?
        return if already_subscribed?

        load_choice
        load_billing_details
        @address_ready = address_chosen?
        @gate = build_gate if (@method || @free_order) && @address_ready
      end

      def create
        authorize BetterTogether::Billing::Order, :checkout?
        return if already_subscribed?

        load_choice
        return redirect_to billing_order_path(placed_order_id, locale: I18n.locale) if placed_order_id

        reason = early_refusal
        return render_again(reason) if reason

        @gate = build_gate
        return render_again(:not_ready) unless @gate.ready?
        return render_again(:accept_all) unless accepted_everything_missing?

        place_order
      end

      private

      def load_choice
        @method = chosen_method
        @parts = chosen_parts
        @renew_with = chosen_renewal_method
      end

      # The billing address comes first: tax and what the buyer may use to pay both depend on where they are. It counts as
      # chosen when the buyer sent one of their own addresses, or a new one with its country and state. A free order has none.
      def address_chosen?
        return true if @free_order
        return true if @address
        return false if @address_error

        id = params[:billing_address_id].to_s
        return @addresses.any? { |address| address.id == id } unless id == 'new'

        new_address_params.values_at(:line1, :country_id, :state_id).all?(&:present?)
      end

      def new_address_params = params.fetch(:billing_address, {}).permit(*Checkout::BillingAddressChoice::NEW_ATTRIBUTES)

      # The address as the next forms carry it: the buyer's choice, and the new address when that is what was chosen.
      # Once a new address has been saved (an order refused after that), the saved one is carried, so a retry cannot save it twice.
      def carried_address_fields
        return { billing_address_id: @address.id } if @address

        fields = { billing_address_id: params[:billing_address_id].presence, make_default_billing: params[:make_default_billing].presence }
        fields[:billing_address] = new_address_params.to_h if params[:billing_address_id] == 'new'
        fields.compact
      end
      helper_method :carried_address_fields

      # Which step of the progress bar the buyer is on.
      def checkout_step
        return :agreements if @free_order
        return :address if params[:step] == 'address'
        return :agreements if @method && @address_ready
        return :method if @address_ready
        return :address if params[:billing_address_id].present?

        :review
      end
      helper_method :checkout_step

      # The address of a checkout page: what is being bought, and (with `address:`) the billing address chosen so far.
      # `step: 'address'` goes back to the address step instead of on to the next one.
      def checkout_page_params(address: false, step: nil)
        params_hash = { item_param => @plan.id, add_on_ids: @add_ons.map(&:id).presence, step: }
        params_hash[:quantity] = @quantity if @plan.is_a?(BetterTogether::Billing::Price)
        params_hash[:rollover] = '0' if @rollover_offered && !@rolled
        params_hash.merge!(carried_address_fields) if address
        params_hash.compact
      end
      helper_method :checkout_page_params

      # An order that costs nothing has no tax to work out, so it asks for no billing address either.
      def load_billing_details
        return if @free_order

        load_addresses
        load_tax_preview
      end

      def load_addresses
        options = Checkout::BillingAddressOptions.new(platform: billing_owner, person: current_user.person,
                                                      selected_id: @address&.id || params[:billing_address_id])
        @addresses = options.addresses
        @selected_address_id = options.selected_id
        @new_address = @refused_address || options.blank_address
      end

      def platform_plans = billing_owner.billing_plans.sold_by_platform

      # What is being bought: a plan (a primary plan, or an add-on the buyer may buy on its own because they hold a plan it extends)
      # or one price of a product. Either way it is `@plan`, the main line of the order.
      def set_plan
        @plan = find_item
        return refuse_purchase unless purchasable_by_buyer?

        @quantity = @plan.recurring? ? 1 : params[:quantity].to_i.clamp(1, MAX_QUANTITY)
        set_rollover
      end

      # A repeating date-based price bought late in its term may offer to run on through the next full term. The buyer takes it unless
      # the page sent `rollover=0`.
      def set_rollover
        @rollover_offered = @plan.is_a?(BetterTogether::Billing::Price) && @plan.rollover_offered?
        @rolled = @rollover_offered && params[:rollover] != '0'
      end

      def find_item
        return platform_prices.active.find(params[:price_id]) if params[:price_id].present?

        # A plan is bought through the price it is sold at today.
        platform_plans.active.find(params[:plan_id]).current_price or raise ActiveRecord::RecordNotFound
      end

      # An extra that only needs something first says what, on the billing page; anything else is not found.
      def refuse_purchase
        reason = @plan.purchasable? && policy(@plan).try(:locked_reason)
        return render_not_found unless reason

        redirect_to billing_hub_path(locale: I18n.locale), alert: reason
      end

      # A price must be on sale; an extra (a top-up that needs a plan) is bought alone only by someone who holds what it needs.
      def purchasable_by_buyer?
        @plan.purchasable? && (@plan.extra? ? policy(@plan).buy_alone? : policy(@plan).purchase?)
      end

      def platform_prices = billing_owner.billing_prices.sold_by_platform

      # The query parameter that names the main item, for the forms to carry.
      def item_param = :price_id
      helper_method :item_param

      # The extras offered on this plan's order, and the ones the buyer ticked.
      def set_add_ons
        @available_add_ons = offered_add_ons
        chosen = Array(params[:add_on_ids]).map(&:to_s)
        @add_ons = @available_add_ons.select { |add_on| chosen.include?(add_on.id) }
        # Ticked earlier but no longer offered: the buyer is told rather than left with a quietly changed order.
        @dropped_add_ons = chosen - @add_ons.map(&:id)
        @purchasables = [@plan, *@add_ons]
        @first_term_cents = first_term_cents
        @order_cents = order_cents
        @free_order = @purchasables.all?(&:free?)
      end

      def order_cents = (first_term_cents * @quantity) + @add_ons.sum(&:amount_cents)

      # What the first term costs: a share of the price for a term that ends on a date and is joined part way through.
      def first_term_cents
        @plan.is_a?(BetterTogether::Billing::Price) ? @plan.first_term_amount_cents(rolled: @rolled.present?) : @plan.amount_cents
      end

      # Only extras this buyer may buy with the item being bought, at the newest price of each product, in its currency.
      def offered_add_ons
        return [] if @plan.extra?

        offered_extra_prices.select { |price| policy(price).purchase? && requirements_met?(price) }
                            .sort_by { |price| [price.amount_cents, price.id] }
      end

      # The price of each extra product in the currency of what is being bought: the steward's primary one,
      # else the newest on sale.
      def offered_extra_prices
        prices = platform_prices.active.extras.where(currency: @plan.currency).includes(:product).order(:created_at)
        prices.select(&:purchasable?).group_by(&:product_id).values.map { |group| group.find(&:primary?) || group.last }
      end

      # Whether what is being bought (or already held) satisfies what the extra needs.
      def requirements_met?(add_on)
        BetterTogether::Billing::PurchaseRequirements::Evaluate.call(dependent: add_on, person: current_user.person, in_order: [@plan]).met?
      end

      def set_choices
        @purpose = Checkout::Methods.new(platform: billing_owner, plan: @plan).purpose
        choices = Checkout::Methods.call(platform: billing_owner, plan: @plan, buyer: current_user.person, add_ons: @add_ons)
        @choices = billing_manager? ? choices : choices.select(&:available?)
        # Store credit the buyer has none of yet stays a choice for future renewals, though it cannot pay now.
        @renewal_choices = choices.select(&:renewable?)
      end

      # A buyer is offered only the ways they can pay by now, so a method that is not set up, not allowed for this purchase, or
      # store credit they have none of never shows. Someone who manages billing sees the rest, each with its reason.
      def billing_manager? = policy(BetterTogether::Billing::ProcessorSetting).index?

      # Only a method this plan offers and the platform has switched on.
      def chosen_method
        return if @free_order

        @choices.find { |choice| choice.available? && choice.name == params[:payment_method].to_s }&.name
      end

      def build_gate
        Checkout::AgreementGate.new(platform: billing_owner, purpose: @purpose, signer: current_user.person, purchasables: @purchasables,
                                    payment_method: [@method, *@parts.map { |part| part[:payment_method] }].compact)
      end

      # The parts the buyer asked to pay now, by ways other than the one that takes the rest: an amount beside each. Only the
      # ways this plan offers, only positive amounts.
      def chosen_parts
        @choices.filter_map do |choice|
          next if !choice.available? || choice.name == @method

          cents = part_cents(choice.name)
          { payment_method: choice.name, amount_cents: cents } if cents.positive?
        end
      end

      def part_cents(name)
        value = params.dig(:part_amounts, name)
        value.present? ? Currency.to_minor(value, @plan.currency).to_i : 0
      end

      def parts_cents = @parts.sum { |part| part[:amount_cents] }

      # What each renewal of a subscription is paid by: one of the ways this plan offers that the platform settles itself.
      def chosen_renewal_method
        return unless @purpose == 'subscription'

        @renewal_choices.find { |choice| choice.name == params[:renew_with].to_s }&.name
      end

      # Every agreement still missing has its box ticked. Anything the buyer already accepted in its
      # current form needs no tick. The boxes and their names are the shared agreement mechanism's.
      def accepted_everything_missing?
        @gate.missing.all? { |agreement| params[helpers.agreement_acceptance_param_name(agreement)] == '1' }
      end

      # Why the order cannot go ahead before the agreements are looked at, if it cannot.
      def early_refusal
        return :method_not_available unless @method || @free_order
        return :order_changed if order_changed?
        return @address_error unless address_ok?

        :parts_too_large if parts_too_large?
      end

      # The total the buyer saw when they ticked extras. If an add-on was withdrawn or repriced since, they confirm again.
      def order_changed?
        @dropped_add_ons.any? || (params[:expected_total_cents].present? && params[:expected_total_cents].to_i != @order_cents)
      end

      # A form token is good for one order: repeating the submit (double click, back and resend) lands on the order already placed.
      def placed_order_id
        token = params[:checkout_token].presence
        token && session.dig(:billing_checkout_orders, token)
      end

      def remember_placed_order(order)
        token = params[:checkout_token].presence or return
        placed = (session[:billing_checkout_orders] ||= {})
        placed[token] = order.id
        placed.shift while placed.size > 20
      end

      def ticked_agreement_identifiers
        return [] unless @gate&.ready?

        @gate.missing.select { |agreement| params[helpers.agreement_acceptance_param_name(agreement)] == '1' }.map(&:identifier)
      end

      def place_order
        @gate.accept!(method: 'checkout', context: { request: })
        order = Orders::Place.call(platform: billing_owner, buyer: current_user.person, purpose: @purpose,
                                   line_items: @purchasables.each_with_index.map do |purchasable, index|
                                     { purchasable:, quantity: index.zero? ? @quantity : 1, rolled_over: index.zero? && @rolled.present? }
                                   end,
                                   renewal_payment_method: @renew_with, billing_address: @address, **how_to_pay)
        redirect_after_place(order)
      rescue Orders::Place::Refused, Checkout::AgreementGate::NotReady => e
        refused_checkout(e)
      end

      def refused_checkout(error)
        return redirect_to_existing(error.existing) if error.is_a?(Orders::Place::AlreadySubscribed)

        Rails.logger.warn("[billing] checkout refused: #{error.class}")
        render_again(:refused)
      end

      # A person keeps one subscription per plan: asking for it again goes to the one they have, or to the order waiting for payment.
      def already_subscribed?
        return false unless @plan.recurring?

        existing = Subscriptions::Existing.call(platform: billing_owner, person: current_user.person, plan: @plan.product)
        redirect_to_existing(existing) if existing
        existing.present?
      end

      def redirect_to_existing(existing)
        key = existing.is_a?(Order) ? 'already_ordered' : 'already_subscribed'
        path = if existing.is_a?(Order)
                 billing_order_path(existing, locale: I18n.locale)
               else
                 billing_subscription_path(existing, locale: I18n.locale)
               end
        redirect_to path, alert: t("better_together.billing.checkout.#{key}", plan: @plan.product.name)
      end

      def redirect_after_place(order)
        remember_placed_order(order)
        redirect_to billing_order_path(order, locale: I18n.locale), notice: t('better_together.billing.checkout.placed')
      end

      def address_ok? = @free_order || choose_address

      # The buyer's billing address: one of theirs, or a new one typed in. Every order that costs something needs one with a chosen
      # country and state; a free one needs none.
      def choose_address
        result = Checkout::BillingAddressChoice.call(platform: billing_owner, person: current_user.person,
                                                     address_id: params[:billing_address_id], new_address: params[:billing_address],
                                                     make_default: params[:make_default_billing] == '1')
        @refused_address = result.address unless result.ok?
        @address_error = :"address_#{result.error}" unless result.ok?
        @address = result.address if result.ok?
      end

      # Parts asked for, with the chosen way taking the rest; or just the chosen way, which pays the whole of it.
      def how_to_pay
        return {} if @free_order
        return { payment_method: @method } if @parts.empty?

        { payments: [*@parts, { payment_method: @method }] }
      end

      # The agreement step comes back with the boxes the buyer had ticked, so one slip does not
      # send them back through every agreement. The tick is only a convenience: create asks again.
      def render_again(reason)
        @error = reason
        load_billing_details
        @address_ready = address_chosen?
        @gate ||= build_gate if (@method || @plan.free?) && @address_ready
        @ticked_agreements = ticked_agreement_identifiers
        render :new, status: :unprocessable_content
      end
    end
  end
end
