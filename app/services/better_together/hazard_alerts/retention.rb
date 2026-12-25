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
        # An expired alert the feed still lists is kept, or it would be issued again.
        expired = Alert.where(expires_at: ...@cutoff)
        stale = Alert.where(ended_at: ...@cutoff)
                     .or(expired.where(last_seen_at: nil))
                     .or(expired.where(last_seen_at: ...@cutoff))
        eligible = stale.count
        { dry_run: @dry_run, eligible_count: eligible, deleted_count: @dry_run ? 0 : stale.delete_all }
      end
    end
  end
end
