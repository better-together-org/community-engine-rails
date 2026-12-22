# frozen_string_literal: true

module BetterTogether
  module Billing
    module Payments
      # Marks a payment as paid and settles its order. Safe to repeat: a payment that already
      # succeeded is returned as it is.
      #
      # `reference` is the processor's id for the charge. Because the processor, not our hold, is the
      # authority on whether money arrived, a reference lets a payment we had already given up on
      # (failed, or cancelled when the order lapsed) succeed after all: a card retried in the same
      # checkout, a session that outlived the hold. Without a reference only an in-flight payment can
      # succeed, so nothing marks money received on a guess.
      #
      # `amount_cents` is what was actually charged, and `pay_charge` links the Pay charge that recorded it.
      # Core works out the tax and asks the processor for that amount, so a charge that differs from what
      # we asked for is recorded as charged and flagged to the operators for review (`payment_amount_mismatch`),
      # never taken as right without a word. `taxes` (ChargedTax list, nil when the processor does not say) is the tax it
      # charged; when this one payment is the whole order, the order takes the charged amounts (see Orders::RecordCharged).
      #
      # If the order was cancelled meanwhile nobody is owed the money. The payment is recorded (it did
      # arrive), the order is left cancelled, a refund is recorded as pending for the processor to make,
      # and the operators are told.
      class Succeed
        def self.call(...) = new(...).call

        def initialize(payment, reference: nil, amount_cents: nil, pay_charge: nil, taxes: nil)
          @payment = payment
          @reference = reference
          @amount_cents = amount_cents
          @pay_charge = pay_charge
          @taxes = taxes
        end

        def call
          payment.with_lock { settle_payment }
          orphan! if payment.orphaned?
          flag_mismatch
          Orders::Settle.call(payment.order)
          part_received if payment.succeeded?
          payment
        end

        private

        attr_reader :payment, :reference, :amount_cents, :pay_charge, :taxes

        # The payment, and, for money Community Engine settles itself, the Pay charge that records it.
        def settle_payment
          return unless succeedable?

          @asked_cents = payment.amount_cents
          payment.update!(success_attributes)
          LocalSettlement.record!(payment)
        end

        # The charge is not what core asked for, or the tax in it is not. Once per payment.
        def flag_mismatch
          return unless @asked_cents && payment.succeeded?

          reviewed = Orders::RecordCharged.call(order: payment.order, payment:, asked_cents: @asked_cents, taxes:)
          return unless reviewed || payment.amount_cents != @asked_cents

          Notifications.deliver('payment_amount_mismatch', subject: payment, dedupe_key: "amount-mismatch:#{payment.id}")
        end

        def succeedable?
          payment.in_flight? || ((payment.failed? || payment.cancelled?) && reference.present?)
        end

        def success_attributes
          { status: 'succeeded', paid_at: Time.current, failure_code: nil,
            processor_reference: reference.presence || payment.processor_reference,
            amount_cents: amount_cents.presence || payment.amount_cents, pay_charge: pay_charge || payment.pay_charge }
        end

        # A part that leaves the order still unpaid tells both sides how much came in and how much is left; the payment
        # that completes the order is told as "paid" (Settle), so it is not announced twice. Once per payment.
        def part_received
          order = payment.order.reload
          return unless order.partially_paid?

          Notifications.deliver('order_part_received', subject: payment, dedupe_key: "part-received:#{payment.id}")
        end

        # The refund is recorded once (a fixed key), whatever number of times this runs.
        def orphan!
          Refunds::Issue.call(payment:, amount_cents: payment.amount_cents, idempotency_key: "orphan:#{payment.id}", status: 'pending',
                              reason: 'cancelled_order', notify: false, record_only: true)
          Notifications.deliver('payment_orphaned', subject: payment, dedupe_key: "orphan:#{payment.id}")
        rescue Refunds::Record::Refused # Issue::Refused is one
          nil # already recorded in full
        end
      end
    end
  end
end
