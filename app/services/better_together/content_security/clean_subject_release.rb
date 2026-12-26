# frozen_string_literal: true

module BetterTogether
  module ContentSecurity
    # Releases the review Subject still waiting on its first scan once the Item for the same blob
    # is clean. A subject a person or rule has already decided on is never touched.
    class CleanSubjectRelease
      AWAITING_SCAN = { lifecycle_state: 'pending_scan', aggregate_verdict: 'review_required' }.freeze

      def self.call(item)
        return 0 unless item.lifecycle_state_clean? && item.releasable?

        Subject.where(subject_type: item.attachable_type, subject_id: item.attachable_id,
                      attachment_name: item.attachment_name, active_storage_blob_id: item.blob_id, **AWAITING_SCAN)
               .to_a
               .each { |subject| release!(subject) }
               .size
      end

      def self.release!(subject)
        subject.update!(lifecycle_state: 'approved_private', aggregate_verdict: 'clean', released_at: Time.current)
      end
      private_class_method :release!
    end
  end
end
