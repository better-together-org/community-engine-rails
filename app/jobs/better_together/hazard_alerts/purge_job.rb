# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Daily retention pass; also runs after sources are switched off, while old rows remain.
    class PurgeJob < BaseJob
      queue_as :maintenance

      def self.work_available?
        Alert.exists?
      end

      def perform(dry_run: false)
        result = Retention.new(dry_run:).call
        Rails.logger.info("[HazardAlerts::PurgeJob] #{result.to_json}")
        result
      end
    end
  end
end
