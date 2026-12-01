# frozen_string_literal: true

module BetterTogether
  module Billing
    module Refunds
      # The one way to give money back, whatever settled it. A payment Community Engine settles itself (cash, a cheque, an
      # e-transfer, store credit) is recorded at once (Record). A payment a processor holds is started here:
      # Core writes the refund first, as `pending`, under its own
      # idempotency key, and only then asks the processor (DispatchRefundJob, after the transaction has committed, so a
      # rolled-back approval can never leave money moved with no record of it). The processor is given that same key, so a
      # retried request cannot refund twice. Repeating the call returns the refund already started.
      class Issue
        class Refused < Record::Refused; end

        def self.call(...) = new(...).call

        # `status` and `notify` only matter for money settled here (they are Record's); a processor refund is always pending and
        # quiet until the processor answers. `record_only` lets a processor payment its adapter cannot refund be recorded
        # pending for a steward to hand back, instead of refused.
        def initialize(payment:, amount_cents:, idempotency_key:, reason: nil, recorded_by: nil, status: nil, notify: true, # rubocop:disable Metrics/ParameterLists
                       record_only: false)
          @payment = payment
          @amount_cents = amount_cents
          @idempotency_key = idempotency_key
          @reason = reason
          @recorded_by = recorded_by
          @status = status
          @notify = notify
          @record_only = record_only
        end

        # The pending refund, with its dispatch queued.
        def call
          return settle_here unless payment.remote?
          return send_to_processor if self.class.refundable_here?(payment)
          return settle_here(status: 'pending', notify: false) if record_only

          raise Refused, I18n.t('better_together.billing.refunds.processor_cannot_refund')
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

        attr_reader :payment, :amount_cents, :idempotency_key, :reason, :recorded_by, :status, :notify, :record_only

        def send_to_processor
          refund = Record.call(payment:, amount_cents:, idempotency_key:, status: 'pending', reason:, recorded_by:, notify: false)
          enqueue(refund)
          refund
        rescue Record::Refused => e
          raise Refused, e.message
        end

        def settle_here(status: self.status, notify: self.notify)
          Record.call(payment:, amount_cents:, idempotency_key:, status:, reason:, recorded_by:, notify:)
        rescue Record::Refused => e
          raise Refused, e.message
        end

        # Only a refund still waiting on the processor is sent; a repeat of a request already sent is left alone.
        def enqueue(refund)
          return unless refund.status == 'pending' && refund.processor_reference.blank?

          ActiveRecord.after_all_transactions_commit { DispatchRefundJob.perform_later(refund.id) }
        end
      end
    end
  end
end
