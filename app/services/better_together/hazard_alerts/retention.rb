# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Deletes alerts that ended or expired more than KEEP ago.
    class Retention
      KEEP = 90.days

      def initialize(now: Time.current, dry_run: false)
        @cutoff = now - KEEP
        @dry_run = dry_run
      end

      def call
        stale = Alert.where(ended_at: ...@cutoff).or(Alert.where(expires_at: ...@cutoff))
        eligible = stale.count
        { dry_run: @dry_run, eligible_count: eligible, deleted_count: @dry_run ? 0 : stale.delete_all }
      end
    end
  end
end
