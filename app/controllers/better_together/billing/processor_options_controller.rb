# frozen_string_literal: true

module BetterTogether
  module Billing
    # Option lists for the processor-backed selects of the plan form (products, prices,
    # currencies, intervals), fetched live from the platform's own processor account and
    # served as plain JSON for the SlimSelect controller.
    #
    # Only {value, text} rows leave this controller, as plain text; a vendor object is
    # never returned. The processor and the kind are checked against what is configured, so
    # nothing a request names is resolved or called unless it was offered. Results are
    # cached for a minute per platform, so typing in the box does not become an API call
    # per keystroke.
    class ProcessorOptionsController < ApplicationController
      include OwnerScoped

      after_action :verify_authorized

      CACHE_TTL = 1.minute
      FAILURE_TTL = 15.seconds
      MAX_SEARCH = 100
      MAX_LIMIT = 50
      DEFAULT_LIMIT = 25
      UNAVAILABLE_HEADER = 'X-Billing-Lookup-Error'

      def index
        authorize BetterTogether::Billing::Plan, :lookup?
        return head(:unprocessable_content) unless processor_known? && kind_allowed?

        render json: option_rows
      end

      private

      # The rescue lives here, not on #index, so it can never swallow the authorization
      # failure raised above it.
      def option_rows
        options.map(&:to_select_option)
      rescue ProcessorAdapter::LookupError => e
        unavailable(e)
      rescue StandardError => e
        BetterTogether.report_error(e, context: { processor: processor, kind: kind })
        unavailable(e)
      end

      # The processors this platform has configured; anything else is refused.
      def processor
        @processor ||= BetterTogether::Billing::Configuration.processors_for(billing_owner).map(&:to_s).find { |name| name == params[:processor].to_s }
      end

      def context
        @context ||= BetterTogether::Billing::Configuration.context_for(billing_owner, processor) if processor
      end

      def adapter
        @adapter ||= BetterTogether::Billing.processor_adapter(processor) if processor
      end

      # A plan with no processor (paid by cash, cheque or e-transfer) still picks its currency and interval from core's own lists.
      def processor_known? = adapter.present? || (params[:processor].blank? && core_kind?)

      def kind = params[:kind].to_s

      def kind_allowed?
        served_by_adapter? || core_kind?
      end

      def served_by_adapter?
        adapter.present? && adapter.supports?(:lookups) && adapter.lookup_kinds.map(&:to_s).include?(kind)
      end

      def core_kind? = %w[currencies intervals].include?(kind)

      def search = params[:search].to_s.strip.first(MAX_SEARCH)

      def limit
        requested = params[:limit].presence&.to_i
        requested ? requested.clamp(1, MAX_LIMIT) : DEFAULT_LIMIT
      end

      # Only the narrowing keys a lookup understands, each a short string.
      def scope = params.fetch(:scope, {}).permit(:product).to_h.transform_values { |value| value.to_s.first(200) }

      # A failure is remembered for a few seconds, so an outage at the processor is not
      # called again on every keystroke.
      def options
        raise ProcessorAdapter::LookupError, 'lookup failed recently' if Rails.cache.exist?(failure_key)

        Rails.cache.fetch(cache_key, expires_in: CACHE_TTL) { fetch_options }
      rescue StandardError
        Rails.cache.write(failure_key, true, expires_in: FAILURE_TTL) unless Rails.cache.exist?(failure_key)
        raise
      end

      def fetch_options
        rows = served_by_adapter? ? adapter.lookup(context:, kind:, search:, scope:, limit:) : []
        rows = core_rows if rows.empty? && core_kind?
        limit_to_what_core_accepts(rows).first(limit)
      end

      def failure_key = ['billing-lookup-failed', *cache_key]

      # Currencies and intervals are checked by Plan's own validations, so offer only those.
      def limit_to_what_core_accepts(rows)
        accepted = { 'currencies' => Plan::SUPPORTED_CURRENCY_CODES, 'intervals' => Plan::BILLING_INTERVALS }[kind]
        rows = rows.select { |row| accepted.include?(row.value.to_s) } if accepted
        kind == 'currencies' ? limit_to_enabled_currencies(rows) : rows
      end

      # Once a steward has chosen the currencies, only those are offered.
      def limit_to_enabled_currencies(rows)
        return rows unless Configuration.currencies_chosen?(billing_owner)

        enabled = Configuration.enabled_currencies(billing_owner)
        rows.select { |row| enabled.include?(row.value.to_s) }
      end

      # The fallback list when the processor has no lookup of its own for the kind.
      def core_rows
        core_values.map { |value| LookupOption.new(value:, text: value) }
                   .select { |row| search.blank? || row.text.downcase.include?(search.downcase) }
      end

      # What the processor supports, or core's own lists when no processor is named (an offline plan).
      def core_values
        if kind == 'currencies'
          adapter&.supported_currencies || Plan::SUPPORTED_CURRENCY_CODES
        else
          adapter&.supported_intervals || Plan::BILLING_INTERVALS
        end
      end

      def cache_key
        ['billing-lookup', billing_owner.id, processor, kind, scope.sort.to_h, search.downcase, limit,
         Configuration.enabled_currencies(billing_owner)]
      end

      # The steward's picker shows a message; the cause is logged, never sent.
      def unavailable(error)
        Rails.logger.warn("[billing] lookup unavailable for #{processor} #{kind}: #{error.class}")
        response.set_header(UNAVAILABLE_HEADER, 'unavailable')
        []
      end
    end
  end
end
