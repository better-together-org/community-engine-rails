# frozen_string_literal: true

module BetterTogether
  module Billing
    module Subscriptions
      # A processor renewed a subscription and was paid: record it as a paid order with its payment, so the money and
      # its tax are reported and can be refunded. The money has already moved, so no agreement, method or stock check
      # can refuse it. Safe to repeat: `reference` (the processor's invoice id) records one order.
      #
      #   RecordRenewal.call(term:, reference: 'in_1', amount_cents: 3449, taxes: [ChargedTax], charge_reference: 'ch_1')
      #
      # `price_references:` are the processor's price ids on the invoice: a plan change waiting for one of them takes effect first.
      class RecordRenewal
        def self.call(...) = new(...).call

        # `charge` takes what the processor knows of the charge: `charge_reference:` and the `pay_charge:` that records it.
        def initialize(term:, reference:, amount_cents:, taxes: nil, price_references: [], **charge) # rubocop:disable Metrics/ParameterLists
          @price_references = Array(price_references)
          @term = term
          @reference = reference.to_s
          @amount_cents = amount_cents
          @taxes = taxes
          @charge_reference, @pay_charge = charge.values_at(:charge_reference, :pay_charge)
        end

        def call
          apply_waiting_change
          return if amount_cents.to_i.zero?

          payment = Order.transaction { recorded || record }
          Payments::Succeed.call(payment, reference: charge_reference.presence || reference, amount_cents:, pay_charge:, taxes:)
          payment.order.reload
        end

        private

        attr_reader :term, :reference, :amount_cents, :taxes, :charge_reference, :pay_charge, :price_references

        def apply_waiting_change
          ChangePlan.apply(term) if price_references.include?(term.pending_price&.processor_price_id.presence)
        end

        def platform = term.platform
        def processor = term.pay_subscription.customer.processor
        def key = "renewal:#{reference}"

        # The lock makes two deliveries of the same invoice take turns, so only one order is made.
        def recorded
          Order.connection.execute("SELECT pg_advisory_xact_lock(#{Zlib.crc32("#{platform.id}:#{key}")})")
          Payment.find_by(platform_id: platform.id, idempotency_key: key)
        end

        def record
          order = build_order
          order.save!
          order.update!(status: 'awaiting_payment', placed_at: Time.current)
          order.payments.create!(platform_id: platform.id, processor:, currency: order.currency, idempotency_key: key,
                                 amount_cents: order.total_cents.nonzero? || amount_cents)
        end

        def build_order
          order = platform.billing_orders.build(order_attributes)
          add_line(order)
          Orders::ApplyTax.call(order, TaxNow.result(term:, seller: order.seller, at: Time.current))
        end

        def order_attributes
          { buyer: term.payer, on_behalf_of: term.beneficiary, subject: term, purpose: 'subscription', status: 'draft',
            currency: term.currency, seller: starting_order&.seller, pay_subscription: term.pay_subscription }
        end

        def add_line(order)
          line = order.line_items.build(platform_id: platform.id, position: 0, purchasable: term.price, quantity: 1,
                                        currency: term.currency, unit_amount_cents: term.unit_amount_cents)
          line.snapshot_translations(:description) { |locale| term.price.purchasable_description_in(locale) }
        end

        def starting_order = @starting_order ||= platform.billing_orders.where(subject: term).order(:created_at).first
      end
    end
  end
end
