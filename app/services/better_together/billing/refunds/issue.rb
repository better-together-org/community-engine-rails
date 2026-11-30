# frozen_string_literal: true

module BetterTogether
  module Billing
    module Refunds
      # Starts a refund of a payment the processor holds. Core writes the refund first, as `pending`, under its own
      # idempotency key, and only then asks the processor (DispatchRefundJob, after the transaction has committed, so a
      # rolled-back approval can never leave money moved with no record of it). The processor is given that same key, so a
      # retried request cannot refund twice. Repeating the call returns the refund already started.
      class Issue
        class Refused < StandardError; end

        def self.call(...) = new(...).call

        def initialize(payment:, amount_cents:, idempotency_key:, reason: nil, recorded_by: nil)
          @payment = payment
          @amount_cents = amount_cents
          @idempotency_key = idempotency_key
          @reason = reason
          @recorded_by = recorded_by
        end

        # The pending refund, with its dispatch queued.
        def call
          raise Refused, I18n.t('better_together.billing.refunds.processor_cannot_refund') unless self.class.refundable_here?(payment)

          refund = Record.call(payment:, amount_cents:, idempotency_key:, status: 'pending', reason:, recorded_by:, notify: false)
          enqueue(refund)
          refund
        rescue Record::Refused => e
          raise Refused, e.message
        end

        # A processor payment whose adapter can make refunds, for a platform that has a context for it.
        def self.refundable_here?(payment)
          return false unless payment.remote?

          adapter = Billing.processor_adapter(payment.processor)
          adapter&.supports?(:refunds) && Configuration.context_for(payment.platform, payment.processor).present?
        rescue ProcessorAdapter::ContractError
          false
        end

        private

        attr_reader :payment, :amount_cents, :idempotency_key, :reason, :recorded_by

        # Only a refund still waiting on the processor is sent; a repeat of a request already sent is left alone.
        def enqueue(refund)
          return unless refund.status == 'pending' && refund.processor_reference.blank?

          ActiveRecord.after_all_transactions_commit { DispatchRefundJob.perform_later(refund.id) }
        end
      end
    end
  end
end
