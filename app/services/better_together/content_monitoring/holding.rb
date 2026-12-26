# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # Holding what a severe match flagged, and telling the writer and reviewers once the save is in.
    module Holding
      private

      # Only a severe match holds, and only what a member posted; a release is a reviewer's to make.
      def hold_time(worst)
        Time.current if !@existing && worst.severity == 'high' && record.is_a?(BetterTogether::Holdable)
      end

      def announce_hold(report)
        column = BetterTogether::Holdable.writer_column(record.class)
        writer = column && BetterTogether::Person.find_by(id: record[column])
        return unless writer

        after_save_is_committed { BetterTogether::ContentHeldNotifier.with(record: report).deliver_later(writer) }
      end

      # The check runs inside the member's save; a delivery job must not run before its rows exist.
      def after_save_is_committed(&)
        ActiveRecord.after_all_transactions_commit(&)
      end

      # No words from the record are copied here: reviewers read them from the record itself.
      def details(matches, worst, digest)
        { platform:, category: worst.category, harm_level: worst.severity == 'high' ? 'high' : 'low',
          requested_outcome: 'content_review', consent_to_contact: false, reason: reason(matches),
          monitoring_digest: digest }
      end
    end
  end
end
