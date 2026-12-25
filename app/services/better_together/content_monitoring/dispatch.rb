# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # Whether a record's words may go to the platform's provider, and queueing them when they may.
    module Dispatch
      # A self-hosted service may check anything. A third party only gets what its writer already shares
      # with others and has consented to send there.
      def self.provider_for(platform, record)
        chosen = platform&.content_monitoring_provider
        return if chosen.blank?

        provider = BetterTogether::ContentMonitoring.providers.find { |known| known.name == chosen }
        provider if provider && (provider.self_hosted? || allowed_out?(record, platform, provider))
      end

      def self.allowed_out?(record, platform, provider)
        column = record&.monitored_writer_column
        column && Shareable.shared?(record) && Consent.given?(record[column], platform, provider.name)
      end
      private_class_method :allowed_out?

      def self.queue(record, platform:, text:)
        provider = provider_for(platform, record)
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
