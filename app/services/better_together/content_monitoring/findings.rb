# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # What the platform's watch list and its scanning provider say about a record's words.
    module Findings
      RATE_WINDOW = 10.minutes
      RATE_LIMIT = 15

      private

      def local_matches(text)
        rules.empty? ? [] : Matcher.new(text, rules, signals: spam_signals?).matches
      end

      # What the platform's own rules and the provider say about these words, so neither replaces the other.
      def findings(matches, text)
        scans = BetterTogether::MonitoringScan.status_flagged.where(scannable: record,
                                                                    digest: Digest::SHA256.hexdigest(text))
        matches + scans.map { |scan| Matcher::Match.new('provider', nil, scan.category, scan.severity) }
      end

      def platform
        @platform ||= record.try(:platform) || Current.platform
      end

      def rules
        @rules ||= BetterTogether::MonitoringRule.active.where(platform_id: platform&.id).to_a
      end

      def spam_signals?
        !record.is_a?(BetterTogether::Content::Block)
      end

      # Chat is quick by nature, and only the record that crosses the limit is flagged.
      def rate_matches
        return [] unless rated? && recent_by_writer == RATE_LIMIT + 1

        [Matcher::Match.new('posting_rate', nil, 'spam_or_scam', 'low')]
      end

      def rated?
        column = record.monitored_writer_column
        column && record.previously_new_record? && record[column] && !record.is_a?(BetterTogether::Message)
      end

      def recent_by_writer
        column = record.monitored_writer_column
        record.class.where(column => record[column], created_at: RATE_WINDOW.ago..).count
      end
    end
  end
end
