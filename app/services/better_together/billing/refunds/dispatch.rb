# frozen_string_literal: true

module BetterTogether
  module Billing
    module Refunds
      # Asks the processor to make a refund core has already recorded as `pending`, with the refund's own idempotency
      # key, then keeps the processor's reference so a later `refund.updated` or `charge.refunded` event finds this refund
      # instead of making a second one. An immediate result settles it (Refunds::Resolve); a pending one waits for the
      # processor's event. No lock is held across the call. If the call raises, the refund stays pending and the error
      # goes to the job to retry: the same key makes a retry safe, even when the first attempt did reach the processor.
      class Dispatch
        def self.call(...) = new(...).call

        def initialize(refund)
          @refund = refund
        end

        def call
          refund.reload
          return refund unless sendable?

          result = adapter.refund(**arguments)
          keep(result)
          refund
        end

        private

        attr_reader :refund

        delegate :payment, to: :refund

        # Pending and not yet sent. One that already has a reference was accepted; its event settles it.
        def sendable?
          refund.status == 'pending' && refund.processor_reference.blank?
        end

        def adapter
          Billing.processor_adapter(payment.processor).tap do |found|
            raise Issue::Refused, "#{payment.processor} cannot make refunds" unless found&.supports?(:refunds)
          end
        end

        def arguments
          { context: Configuration.context_for(payment.platform, payment.processor), payment_reference: payment.processor_reference,
            amount_cents: refund.amount_cents, currency: refund.currency, idempotency_key: refund.idempotency_key,
            reason: refund.reason }
        end

        def keep(result)
          refund.update!(processor_reference: result.reference)
          Resolve.call(refund, status: result.status) if Resolve::RESULTS.include?(result.status.to_s)
        end
      end
    end
  end
end
