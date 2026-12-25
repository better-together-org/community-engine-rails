# frozen_string_literal: true

module BetterTogether
  # Checks member-written text against the platform's watch list and a few spam signals, inside the
  # application. A reviewer may also choose a scanning provider: a self-hosted one checks everything, a third
  # party only what a consenting member has shared. With neither rules nor provider, nothing is checked.
  module ContentMonitoring
    SKIP = :better_together_content_monitoring_skip

    # For the server operator: see WebhookProvider.
    def self.register_provider(provider)
      BetterTogether.register_adapter(:content_monitoring, provider.name, provider)
    end

    def self.providers
      BetterTogether.adapters_for(:content_monitoring).map { |entry| entry[:adapter] }
    end

    # For writes that are not someone saying something now, such as planting a seed packet.
    def self.skip
      earlier = ActiveSupport::IsolatedExecutionState[SKIP]
      ActiveSupport::IsolatedExecutionState[SKIP] = true
      yield
    ensure
      ActiveSupport::IsolatedExecutionState[SKIP] = earlier
    end

    # A failure here must never lose what the person wrote.
    # Returns false when the check itself failed.
    def self.check(record, **)
      return if ActiveSupport::IsolatedExecutionState[SKIP]

      # The savepoint is rolled back before the rescue, so a failed statement cannot abort the member's save.
      record.class.transaction(requires_new: true) { Check.new(record, **).call }
    rescue StandardError => e
      Rails.logger.error("[ContentMonitoring] #{record.class.name} #{record.id}: #{e.class}: #{e.message}")
      Rails.error.report(e, handled: true)
      false
    end
  end
end
