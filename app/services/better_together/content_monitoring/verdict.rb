# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # Applies what a provider said about one scan, once.
    class Verdict
      OUTCOMES = %w[clean flagged].freeze

      def self.apply(scan, data)
        new(scan, data).apply
      end

      def initialize(scan, data)
        @scan = scan
        @data = data.to_h.stringify_keys
      end

      # False when the verdict is unusable or one was already taken: a repeat changes nothing.
      def apply
        return false unless OUTCOMES.include?(data['verdict'])

        scan.with_lock do
          next false unless scan.awaiting_verdict?

          record_and_act
          true
        end
      end

      private

      def record_and_act
        scan.update!(status: data['verdict'], category:, severity:, completed_at: Time.current)
        flag if scan.status_flagged? && current? && new_finding?
      end

      attr_reader :scan, :data

      def category
        return unless data['verdict'] == 'flagged'

        BetterTogether::MonitoringRule::CATEGORIES.include?(data['category']) ? data['category'] : 'other'
      end

      def severity
        return unless data['verdict'] == 'flagged'

        data['severity'] == 'high' ? 'high' : 'low'
      end

      # A verdict about words since rewritten is not acted on; the new words have their own scan.
      def current?
        record = scan.scannable
        record.present? && Digest::SHA256.hexdigest(record.monitored_text) == scan.digest
      end

      # As with the local rules, finding the same thing again in edited words reopens nothing.
      def new_finding?
        !BetterTogether::MonitoringScan.status_flagged
                                       .where(scannable: scan.scannable, category: scan.category, severity: scan.severity)
                                       .where.not(id: scan.id).exists?
      end

      def flag
        Check.new(scan.scannable, platform: scan.platform).flag_from_provider
      end
    end
  end
end
