# frozen_string_literal: true

module BetterTogether
  module Billing
    module Refunds
      # Records money given back against a payment, then settles the order. For cash, a cheque or
      # an e-transfer the seller says they handed it back (`recorded`); for a vendor processor the
      # refund is made there and recorded as `succeeded`. A payment made with store credit is refunded
      # to the buyer's credit, in the same transaction, and is `succeeded` at once (see Credit::Reverse).
      #
      # Repeating the same request (same idempotency key) returns the refund it already made. So does a
      # refund with the same processor reference: core asking the processor for a refund and the
      # processor then reporting that refund are one refund, not two. If that refund is still `pending` and the processor now says it
      # `succeeded` or `failed`, it is resolved (Refunds::Resolve) rather than returned unchanged.
      #
      # The tax inside a refund is pro-rated from the order's tax (never worked out again from today's rates):
      # the refund's share of the order total. The refund that brings the order to fully refunded takes whatever
      # tax is left, so the shares add up to the order's tax to the cent.
      class Record
        class Refused < StandardError; end

        # Only money that moved is announced; a pending, failed or voided refund returned nothing (Resolve tells operators).
        NOTICES = { 'recorded' => 'refund_recorded', 'succeeded' => 'refund_issued' }.freeze

        def self.call(...) = new(...).call

        def initialize(payment:, amount_cents:, idempotency_key:, status: nil, reason: nil, recorded_by: nil, # rubocop:disable Metrics/ParameterLists
                       processor_reference: nil, notify: true)
          @payment = payment
          @amount_cents = amount_cents
          @idempotency_key = idempotency_key.to_s
          @status = status
          @reason = reason
          @recorded_by = recorded_by
          @processor_reference = processor_reference
          @notify = notify
        end

        def call
          refund = DeadlockRetry.run { record }
          settle_pending(refund)
        end

        private

        def record
          # Order first, then the payment (see DeadlockRetry), so this cannot cross a cancel or a settle.
          payment.order.with_lock do
            payment.with_lock do
              already_recorded || make_refund
            end
          end
        rescue ActiveRecord::RecordInvalid => e
          raise Refused, e.record.errors.full_messages.to_sentence
        end

        def make_refund
          payment.refunds.create!(refund_attributes).tap do |refund|
            give_back_credit(refund)
            settle(refund)
          end
        end

        attr_reader :payment, :amount_cents, :idempotency_key, :status, :reason, :recorded_by, :processor_reference, :notify

        # A refund the processor accepted earlier and now reports on: the same refund, finished. Anything else repeated is returned as it is.
        def settle_pending(refund)
          return refund unless refund.status == 'pending' && Resolve::RESULTS.include?(status.to_s)

          Resolve.call(refund, status:)
        end

        def already_recorded
          found = payment.refunds.find_by(idempotency_key:)
          found || (payment.refunds.find_by(processor_reference:) if processor_reference.present?)
        end

        def refund_attributes
          { platform_id: payment.platform_id, amount_cents:, currency: payment.currency, idempotency_key:, status: resolved_status, reason:,
            recorded_by:, processor_reference:, tax_cents: ProRatedTax.new(payment:, amount_cents:).cents }
        end

        # Credit goes back at once; money the seller hands back is recorded; a processor says what it did.
        def resolved_status
          return 'succeeded' if credit_payment?

          status || 'recorded'
        end

        def credit_payment? = Billing.internal_method?(payment.processor)

        def give_back_credit(refund)
          return unless credit_payment?

          Credit::Reverse.call(payment:, amount_cents:, idempotency_key: "reverse:#{refund.id}", refund:, actor: recorded_by)
        rescue Credit::Refused => e
          raise Refused, e.message
        end

        # The payment is refunded in part or in full, then so is its order.
        def settle(refund)
          payment.reload.refresh_refund_status!
          LocalSettlement.sync_refunds!(payment)
          Orders::Settle.call(payment.order)
          return unless notify

          event = NOTICES[refund.status]
          Notifications.deliver(event, subject: refund, actor: recorded_by) if event
        end
      end
    end
  end
end
