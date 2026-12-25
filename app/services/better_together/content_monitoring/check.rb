# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # Checks one saved record and opens, or adds to, the single automated safety case about it.
    class Check
      include Holding
      include Reason

      RATE_WINDOW = 10.minutes
      RATE_LIMIT = 15

      def initialize(record, platform: nil)
        @record = record
        @platform = platform
      end

      def call
        return if rules.empty? && !Dispatch.provider_for(platform)

        text = record.monitored_text
        Dispatch.queue(record, platform:, text:)
        check_locally(text) unless rules.empty?
      end

      # A provider's verdict joins the record's one case. The record's own matches are left as they were.
      def flag_from_provider(category, severity)
        matches = [Matcher::Match.new('provider', nil, category, severity)]
        report = automated_report
        if report.new_record?
          open_case(report, matches, matches.first, nil)
        else
          update_case(report, matches, matches.first, report.monitoring_digest)
        end
      end

      private

      attr_reader :record

      def check_locally(text)
        matches = Matcher.new(text, rules, signals: spam_signals?).matches + rate_matches
        flag(matches) if matches.any?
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

      # The same matches are flagged once, so editing around them does not reopen a case.
      def flag(matches)
        report = automated_report
        digest = digest_of(matches)
        return if report.monitoring_digest == digest

        worst = matches.find { |match| match.severity == 'high' } || matches.first
        report.new_record? ? open_case(report, matches, worst, digest) : update_case(report, matches, worst, digest)
        report
      end

      def automated_report
        BetterTogether::Report.source_monitoring.find_or_initialize_by(reportable: record)
      end

      def digest_of(matches)
        Digest::SHA256.hexdigest(matches.map { |match| "#{match.label}:#{match.value}" }.uniq.sort.join("\n"))
      end

      def open_case(report, matches, worst, digest)
        report.assign_attributes(details(matches, worst, digest))
        report.held_at = hold_time(worst)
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
        return unless reopened || escalated

        after_save_is_committed { BetterTogether::SafetyReportNotificationService.new(report).notify_submission }
      end

      # A hold stays until a reviewer releases it, whatever the text now says.
      def update_report(report, matches, worst, digest)
        held_before = report.held_at
        was_high = report.harm_level == 'high'
        report.assign_attributes(details(matches, worst, digest))
        # One source finding less does not make another's finding go away.
        report.harm_level = 'high' if was_high
        report.held_at = held_before || hold_time(worst)
        report.save!
        announce_hold(report) if report.held_at && !held_before
      end

      def escalate(safety_case, report)
        safety_case.assign_attributes(category: report.category, harm_level: report.harm_level)
        safety_case.lane = safety_case.default_lane
        safety_case.save!
      end

      def reopen(safety_case)
        return false unless safety_case.status_resolved? || safety_case.status_closed_no_action?

        safety_case.update!(status: 'submitted', resolved_at: nil)
      end
    end
  end
end
