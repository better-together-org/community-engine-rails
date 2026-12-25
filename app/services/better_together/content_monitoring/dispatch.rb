# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # Whether a record's words may go to the platform's provider, and queueing them when they may.
    module Dispatch
      # Only a self-hosted service receives anything. A third party needs each member's consent.
      def self.provider_for(platform)
        chosen = platform&.content_monitoring_provider
        return if chosen.blank?

        BetterTogether::ContentMonitoring.providers.find { |provider| provider.name == chosen && provider.self_hosted? }
      end

      def self.queue(record, platform:, text:)
        provider = provider_for(platform)
        return unless provider && text.present?

        scan = BetterTogether::MonitoringScan.find_or_create_by!(
          scannable: record, provider: provider.name, digest: Digest::SHA256.hexdigest(text)
        ) { |created| created.platform = platform }
        return unless scan.previously_new_record?

        ActiveRecord.after_all_transactions_commit { BetterTogether::ContentMonitoringScanJob.perform_later(scan.id) }
      end
    end
  end
end
