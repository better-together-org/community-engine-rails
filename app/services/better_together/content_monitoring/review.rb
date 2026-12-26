# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # What a reviewer does with an automated case. Each step leaves a note on the case, so who read
    # the flagged text, and who decided what, stays on record.
    class Review
      def initialize(safety_case, reviewer)
        @safety_case = safety_case
        @reviewer = reviewer
      end

      # The flagged record's words alone, not the thread or conversation around them.
      def reveal
        record_step('revealed')
        report.reportable&.monitored_text
      end

      def release
        was_held = report.held_at.present?
        report.transaction do
          report.update!(held_at: nil, reviewed_digest: reviewed_words)
          close('closed_no_action', 'released')
        end
        send_what_was_held_back if was_held
      end

      def uphold
        report.transaction do
          report.update!(reviewed_digest: reviewed_words)
          close('resolved', 'upheld')
        end
      end

      private

      attr_reader :safety_case, :reviewer

      def report
        safety_case.report
      end

      # So a verdict that arrives late does not undo the decision.
      def reviewed_words
        text = report.reportable&.monitored_text
        text && Digest::SHA256.hexdigest(text)
      end

      def close(status, step)
        safety_case.update!(status:, resolved_at: Time.current)
        record_step(step)
      end

      def record_step(step)
        body = I18n.with_locale(I18n.default_locale) { I18n.t("better_together.monitoring_rules.review.notes.#{step}") }
        safety_case.notes.create!(author: reviewer, visibility: 'internal_only', body:, platform: safety_case.platform)
      end

      # A broadcast still goes out, followers still hear of a post or reply, and open threads get the reply.
      def send_what_was_held_back
        case (record = report.reportable)
        when BetterTogether::Broadcast then BetterTogether::BroadcastDeliveryJob.perform_later(record.id)
        when BetterTogether::Post then BetterTogether::FollowNoticeJob.perform_later(record)
        when BetterTogether::Comment
          BetterTogether::CommentAppendJob.perform_later(record)
          BetterTogether::FollowNoticeJob.perform_later(record)
        end
      end
    end
  end
end
