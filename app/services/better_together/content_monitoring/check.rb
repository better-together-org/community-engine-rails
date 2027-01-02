# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # Checks one saved record and opens, or adds to, the single automated safety case about it.
    class Check
      include Findings
      include Holding
      include Reason

      # `existing` is a backfill: cases are opened, but nothing already on view is hidden.
      def initialize(record, platform: nil, existing: false, skip_provider: false)
        @record = record
        @platform = platform
        @existing = existing
        @skip_provider = skip_provider
      end

      def call
        outside = Dispatch.provider_for(platform, record, scheduled: true) unless @skip_provider
        return if rules.empty? && !outside

        text = record.monitored_text
        Dispatch.queue(record, platform:, text:) if outside
        check_locally(text) unless rules.empty?
      end

      # A provider's verdict joins the record's one case, unless a reviewer has already decided about
      # these words. It arrives after the save, so what is already on open pages is withdrawn.
      def flag_from_provider
        report = automated_report
        text = record.monitored_text
        return if report.reviewed_digest == Digest::SHA256.hexdigest(text)

        was_held = report.held_at.present?
        add_provider_finding(report, findings(local_matches(text), text))
        record.try(:withdraw_from_open_pages) if report.held_at && !was_held
      end

      private

      attr_reader :record

      def check_locally(text)
        matches = local_matches(text) + rate_matches
        flag(matches, findings(matches, text)) if matches.any?
      end

      # The record's own matches are flagged once, so editing around them does not reopen a case. A severe one
      # is flagged again when the words change after a reviewer's decision, which was about the earlier words.
      def flag(matches, found)
        report = automated_report
        digest = digest_of(matches)
        return if report.monitoring_digest == digest && !rewritten_after_decision?(report, matches)

        report.new_record? ? open_case(report, found, digest) : update_case(report, found, digest)
        report
      end

      def rewritten_after_decision?(report, matches)
        report.reviewed_digest.present? && worst_of(matches).severity == 'high' &&
          report.reviewed_digest != Digest::SHA256.hexdigest(record.monitored_text)
      end

      def add_provider_finding(report, found)
        report.new_record? ? open_case(report, found, nil) : update_case(report, found, report.monitoring_digest)
      end

      def automated_report
        BetterTogether::Report.source_monitoring.find_or_initialize_by(reportable: record)
      end

      def digest_of(matches)
        Digest::SHA256.hexdigest(matches.map { |match| "#{match.label}:#{match.value}" }.uniq.sort.join("\n"))
      end

      def worst_of(matches)
        matches.find { |match| match.severity == 'high' } || matches.first
      end

      def open_case(report, matches, digest)
        worst = worst_of(matches)
        report.assign_attributes(details(matches, worst, digest))
        report.held_at = hold_time(worst)
        report.save!
        announce_hold(report) if report.held_at
      end

      # A new or worse match moves the case with it and tells reviewers again.
      def update_case(report, matches, digest)
        worst = worst_of(matches)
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
