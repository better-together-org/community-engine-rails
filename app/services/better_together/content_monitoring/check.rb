# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # Checks one saved record and opens, or adds to, the single automated safety case about it.
    class Check
      RATE_WINDOW = 10.minutes
      RATE_LIMIT = 15

      def initialize(record)
        @record = record
      end

      def call
        return if rules.empty?

        text = record.monitored_text
        matches = Matcher.new(text, rules).matches + rate_matches
        flag(matches, Digest::SHA256.hexdigest(text)) if matches.any?
      end

      private

      attr_reader :record

      def platform
        @platform ||= record.try(:platform) || Current.platform
      end

      def rules
        @rules ||= BetterTogether::MonitoringRule.active.where(platform_id: platform&.id).to_a
      end

      def rate_matches
        column = record.monitored_writer_column
        return [] unless column && record.previously_new_record? && record[column]

        recent = record.class.where(column => record[column], created_at: RATE_WINDOW.ago..).count
        recent > RATE_LIMIT ? [Matcher::Match.new('posting_rate', nil, 'spam_or_scam', 'low')] : []
      end

      # The same words are flagged once, so saving something unrelated does not reopen a case.
      def flag(matches, digest)
        report = BetterTogether::Report.source_monitoring.find_or_initialize_by(reportable: record)
        return if report.monitoring_digest == digest

        worst = matches.find { |match| match.severity == 'high' } || matches.first
        report.assign_attributes(details(matches, worst, digest))
        report.save!
        reopen(report.safety_case)
        report
      end

      # No words from the record are copied here: reviewers read them from the record itself.
      def details(matches, worst, digest)
        { platform:, category: worst.category, harm_level: worst.severity == 'high' ? 'high' : 'low',
          requested_outcome: 'content_review', consent_to_contact: false, reason: reason(matches),
          monitoring_digest: digest }
      end

      def reason(matches)
        labels = matches.map do |match|
          I18n.t("better_together.monitoring_rules.matches.#{match.label}", value: match.value)
        end
        I18n.t('better_together.monitoring_rules.matched', matches: labels.uniq.to_sentence)
      end

      def reopen(safety_case)
        return unless safety_case&.status_resolved? || safety_case&.status_closed_no_action?

        safety_case.update!(status: 'submitted', resolved_at: nil)
      end
    end
  end
end
