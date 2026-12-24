# frozen_string_literal: true

module BetterTogether
  # Checks member-written text against the platform's watch list and a few spam signals. Nothing leaves the
  # application. A platform with no active rule is not checked at all.
  module ContentMonitoring
    SKIP = :better_together_content_monitoring_skip

    # For writes that are not someone saying something now, such as planting a seed packet.
    def self.skip
      earlier = ActiveSupport::IsolatedExecutionState[SKIP]
      ActiveSupport::IsolatedExecutionState[SKIP] = true
      yield
    ensure
      ActiveSupport::IsolatedExecutionState[SKIP] = earlier
    end

    # A failure here must never lose what the person wrote.
    def self.check(record)
      return if ActiveSupport::IsolatedExecutionState[SKIP]

      # The savepoint is rolled back before the rescue, so a failed statement cannot abort the member's save.
      record.class.transaction(requires_new: true) { Check.new(record).call }
    rescue StandardError => e
      Rails.logger.error("[ContentMonitoring] #{record.class.name} #{record.id}: #{e.class}: #{e.message}")
      Rails.error.report(e, handled: true)
      nil
    end
  end
end
