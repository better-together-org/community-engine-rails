# frozen_string_literal: true

module BetterTogether
  module Safety
    # Operational case opened from a user safety report.
    class Case < PlatformRecord
      self.table_name = 'better_together_safety_cases'

      enum :status, {
        submitted: 'submitted',
        triaged: 'triaged',
        needs_reporter_followup: 'needs_reporter_followup',
        restorative_in_progress: 'restorative_in_progress',
        protective_action_in_effect: 'protective_action_in_effect',
        resolved: 'resolved',
        closed_no_action: 'closed_no_action'
      }, prefix: true

      enum :lane, {
        restorative: 'restorative',
        immediate_safety: 'immediate_safety',
        administrative: 'administrative',
        technical_security: 'technical_security'
      }, prefix: true

      enum :closure_type, {
        restorative_agreement: 'restorative_agreement',
        protective_action: 'protective_action',
        voluntary_resolution: 'voluntary_resolution',
        unsupported: 'unsupported',
        no_action: 'no_action'
      }, prefix: true

      belongs_to :report, class_name: 'BetterTogether::Report', inverse_of: :safety_case
      belongs_to :assigned_reviewer, class_name: 'BetterTogether::Person', optional: true

      has_many :actions, class_name: 'BetterTogether::Safety::Action', dependent: :destroy, inverse_of: :safety_case
      has_many :notes, class_name: 'BetterTogether::Safety::Note', dependent: :destroy, inverse_of: :safety_case
      has_many :agreements, class_name: 'BetterTogether::Safety::Agreement', dependent: :destroy, inverse_of: :safety_case

      # Files of reported content, kept after their author changes or removes it. No screen lists them publicly.
      has_many_attached :evidence_files

      validates :status, presence: true
      validates :lane, presence: true
      validates :category, presence: true
      validates :harm_level, presence: true
      validates :requested_outcome, presence: true

      scope :recent_first, -> { order(created_at: :desc) }
      scope :open_cases, -> { where.not(status: %w[resolved closed_no_action]) }

      delegate :reporter, :reportable, to: :report

      before_validation :set_default_lane, on: :create

      def keep_evidence!(text, record: nil, blobs: [])
        update!(evidence: evidence + [{ 'captured_at' => Time.current.iso8601, 'text' => text }])
        blobs.each { |blob| keep_file!(record, blob) }
      end

      def urgent?
        harm_level == 'urgent'
      end

      def reporter_visible_status
        case status
        when 'submitted', 'triaged'
          'under_review'
        else
          status
        end
      end

      private

      # The case gets its own copy of the scan record, so a held file stays held and one the reply still
      # shows is not sent back for review.
      def keep_file!(record, blob)
        evidence_files.attach(blob) unless evidence_files.blobs.include?(blob)
        BetterTogether::ContentSecurity::Subject.where(subject: record, active_storage_blob_id: blob.id)
                                                .find_each { |original| copy_scan_record!(original) }
      end

      def copy_scan_record!(original)
        name = "evidence_files:embed:#{original.active_storage_blob_id}"
        copy = BetterTogether::ContentSecurity::Subject.find_or_initialize_by(subject: self, attachment_name: name)
        return unless copy.new_record?

        copy.assign_attributes(original.attributes.except('id', 'content_id', 'subject_type', 'subject_id',
                                                          'attachment_name', 'updated_at', 'lock_version'))
        # Pages judge a file by its newest scan record; the case's copy must never outrank the live one.
        copy.created_at = original.created_at - 1.second
        copy.save!
      end

      def set_default_lane
        self.lane = if %w[malware_detected scan_failure].include?(category)
                      'technical_security'
                    elsif urgent? || retaliation_risk?
                      'immediate_safety'
                    elsif %w[spam_or_scam fraud impersonation misinformation].include?(category)
                      'administrative'
                    else
                      'restorative'
                    end
      end
    end
  end
end
