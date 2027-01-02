# frozen_string_literal: true

module BetterTogether
  module Billing
    module Subscriptions
      # Moves the price a processor bills a subscription at, from its next invoice and without charging now. The plan itself
      # changes here only when that invoice is paid (see RecordRenewal), so nothing is given before it is paid for.
      class ProcessorPriceChange
        def initialize(term)
          @term = term
        end

        # The processor can be asked to move it, and it can be moved back: both prices have to exist at the processor.
        def available? = adapter&.supports?(:subscription_price_change) && context.present? && current_reference.present?

        def bills?(price)
          price.processor_price_id.present? && price.product.processor == processor && price.product.tax_category_id == term.plan.tax_category_id
        end

        def call(price)
          adapter.change_subscription_price(context:, subscription_reference: term.pay_subscription.processor_id,
                                            from_reference: current_reference, to_reference: price.processor_price_id,
                                            idempotency_key: "price-change:#{term.id}:#{SecureRandom.uuid}")
        end

        # As #call, for a subscriber's request: a processor failure is reported and becomes a refusal they can read.
        def move(price)
          call(price)
        rescue StandardError => e
          Rails.logger.error("[billing] could not change the processor price for term #{term.id}: #{e.class}")
          BetterTogether.report_error(e, context: { term_id: term.id })
          raise ChangePlan::Refused, :processor_error
        end

        private

        attr_reader :term

        def processor = term.pay_subscription.customer.processor
        def adapter = @adapter ||= Billing.processor_adapter(processor)
        def context = @context ||= Configuration.context_for(term.platform, processor)

        # What the processor is set to bill now: the price waiting to take effect, else the one in use.
        def current_reference = (term.pending_price || term.price).processor_price_id
      end
    end
  end
end
