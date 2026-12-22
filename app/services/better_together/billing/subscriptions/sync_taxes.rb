# frozen_string_literal: true

module BetterTogether
  module Billing
    module Subscriptions
      # Sends each of a platform's processor subscriptions the tax it should carry from its next invoice. With
      # `apply: false` nothing is changed: the rows say what would change. Invoices already made are never touched.
      class SyncTaxes
        Row = Data.define(:term, :reference, :changed, :error)

        def self.call(...) = new(...).call

        def initialize(platform:, apply: false)
          @platform = platform
          @apply = apply
        end

        def call
          processor_terms.filter_map { |term| row_for(term) }
        end

        private

        attr_reader :platform, :apply

        def processor_terms
          platform.billing_subscription_terms.includes(pay_subscription: :customer).reject(&:local?)
                  .reject { |term| term.pay_subscription.canceled? }
        end

        def row_for(term)
          subscription = term.pay_subscription
          adapter = Billing.processor_adapter(subscription.customer.processor)
          context = Configuration.context_for(platform, subscription.customer.processor)
          return unless adapter&.supports?(:subscription_tax) && context

          Row.new(term:, reference: subscription.processor_id, changed: sync(adapter, context, term), error: nil)
        rescue StandardError => e
          failed(term, e)
        end

        def sync(adapter, context, term)
          taxes = TaxNow.call(term:)
          adapter.sync_subscription_taxes(context:, subscription_reference: term.pay_subscription.processor_id, taxes:,
                                          dry_run: !apply, idempotency_key: key_for(term, taxes))
        end

        def key_for(term, taxes)
          fingerprint = Digest::SHA256.hexdigest(taxes.map { |tax| [tax.ref, tax.rate.to_s, tax.inclusive].join(':') }.sort.join(','))
          "tax-sync:#{term.id}:#{fingerprint}:#{Date.current}"
        end

        def failed(term, error)
          Rails.logger.error("[billing] could not sync tax for term #{term.id}: #{error.class}")
          BetterTogether.report_error(error, context: { term_id: term.id })
          Row.new(term:, reference: term.pay_subscription.processor_id, changed: false, error: error.class.name)
        end
      end
    end
  end
end
