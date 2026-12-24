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

        matches = Matcher.new(record.monitored_text, rules, signals: spam_signals?).matches + rate_matches
        flag(matches) if matches.any?
      end

      private

      attr_reader :record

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

      # The same matches are flagged once, so editing around them does not reopen a case.
      def flag(matches)
        report = BetterTogether::Report.source_monitoring.find_or_initialize_by(reportable: record)
        digest = digest_of(matches)
        return if report.monitoring_digest == digest

        worst = matches.find { |match| match.severity == 'high' } || matches.first
        report.new_record? ? open_case(report, matches, worst, digest) : update_case(report, matches, worst, digest)
        report
      end

      def digest_of(matches)
        Digest::SHA256.hexdigest(matches.map { |match| "#{match.label}:#{match.value}" }.uniq.sort.join("\n"))
      end

      def open_case(report, matches, worst, digest)
        report.assign_attributes(details(matches, worst, digest))
        report.held_at = hold_time(report)
        report.save!
        announce_hold(report) if report.held_at
      end

      # A new or worse match moves the case with it and tells reviewers again.
      def update_case(report, matches, worst, digest)
        escalated = report.harm_level != 'high' && worst.severity == 'high'
        update_report(report, matches, worst, digest)
        safety_case = report.safety_case
        return unless safety_case

        reopened = reopen(safety_case)
        escalate(safety_case, report) if escalated
        BetterTogether::SafetyReportNotificationService.new(report).notify_submission if reopened || escalated
      end

      # A hold stays until a reviewer releases it, whatever the text now says.
      def update_report(report, matches, worst, digest)
        held_before = report.held_at
        report.assign_attributes(details(matches, worst, digest))
        report.held_at = held_before || hold_time(report)
        report.save!
        announce_hold(report) if report.held_at && !held_before
      end

      def escalate(safety_case, report)
        safety_case.assign_attributes(category: report.category, harm_level: report.harm_level)
        safety_case.lane = safety_case.default_lane
        safety_case.save!
      end

      # Only a severe match holds, and only what a member posted; a release is a reviewer's to make.
      def hold_time(report)
        Time.current if report.harm_level == 'high' && record.is_a?(BetterTogether::Holdable)
      end

      def announce_hold(report)
        column = BetterTogether::Holdable.writer_column(record.class)
        writer = column && BetterTogether::Person.find_by(id: record[column])
        BetterTogether::ContentHeldNotifier.with(record: report).deliver_later(writer) if writer
      end

      # No words from the record are copied here: reviewers read them from the record itself.
      def details(matches, worst, digest)
        { platform:, category: worst.category, harm_level: worst.severity == 'high' ? 'high' : 'low',
          requested_outcome: 'content_review', consent_to_contact: false, reason: reason(matches),
          monitoring_digest: digest }
      end

      # Stored once and read by reviewers, so not written in the author's language.
      def reason(matches)
        I18n.with_locale(I18n.default_locale) do
          labels = matches.map do |match|
            I18n.t("better_together.monitoring_rules.matches.#{match.label}", value: match.value)
          end
          I18n.t('better_together.monitoring_rules.matched', matches: labels.uniq.to_sentence)
        end
      end

      def reopen(safety_case)
        return false unless safety_case.status_resolved? || safety_case.status_closed_no_action?

        safety_case.update!(status: 'submitted', resolved_at: nil)
      end
    end
  end
end
