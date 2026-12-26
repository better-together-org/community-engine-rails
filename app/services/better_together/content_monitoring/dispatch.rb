# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # Whether a record's words may go to the platform's provider, and queueing them when they may.
    module Dispatch
      # A self-hosted service may check anything. A third party only gets what its writer already shares
      # with others and has consented to send there.
      def self.provider_for(platform, record, scheduled: false)
        chosen = platform&.content_monitoring_provider
        return if chosen.blank?

        provider = BetterTogether::ContentMonitoring.providers.find { |known| known.name == chosen }
        provider if provider && (provider.self_hosted? || allowed_out?(record, platform, provider, scheduled))
      end

      def self.allowed_out?(record, platform, provider, scheduled)
        column = record&.monitored_writer_column
        column && Shareable.shared?(record, scheduled:) && Consent.given?(record[column], platform, provider.name)
      end
      private_class_method :allowed_out?

      def self.queue(record, platform:, text:)
        provider = provider_for(platform, record, scheduled: true)
        return unless sendable?(provider, record, text)

        due = Shareable.due_at(record) unless provider.self_hosted?
        scan = scan_for(record, platform, provider, text)
        send_later(scan.id, due) if scan.previously_new_record? || rescheduled?(record, due)
      end

      def self.sendable?(provider, record, text)
        provider && text.present? && (provider.self_hosted? || by_writer?(record))
      end

      def self.rescheduled?(record, due)
        due && record.try(:saved_change_to_published_at?)
      end

      # Consent covers a member's own words, so only what they save themselves goes to a third party.
      def self.by_writer?(record)
        writer = record[record.monitored_writer_column]
        writer.present? && ::Current.person&.id == writer
      end

      def self.scan_for(record, platform, provider, text)
        BetterTogether::MonitoringScan.find_or_create_by!(
          scannable: record, provider: provider.name, digest: Digest::SHA256.hexdigest(text)
        ) { |created| created.platform = platform }
      end

      def self.send_later(scan_id, due)
        ActiveRecord.after_all_transactions_commit do
          BetterTogether::ContentMonitoringScanJob.set(wait_until: due).perform_later(scan_id)
        end
      end
      private_class_method :sendable?, :rescheduled?, :by_writer?, :scan_for, :send_later
    end
  end
end
