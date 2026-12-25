# frozen_string_literal: true

module BetterTogether
  # One seed packet import into a platform, from upload to planting. The archive sits in private object storage,
  # outside Active Storage attachments, so web and worker processes can both read it and it counts against no quota.
  class SeedImport < BetterTogether::PlatformRecord
    BUSY = %w[staged previewing queued planting].freeze
    STALLED_AFTER = 1.hour

    belongs_to :confirmer, class_name: 'BetterTogether::Person', optional: true

    enum :status, {
      staged: 'staged', previewing: 'previewing', previewed: 'previewed', queued: 'queued',
      planting: 'planting', completed: 'completed', failed: 'failed', cancelled: 'cancelled'
    }, default: :staged, validate: true

    scope :latest_first, -> { order(created_at: :desc) }

    def self.current_for(platform)
      for_platform(platform).where.not(status: 'cancelled').latest_first.first
    end

    def report_data
      report.to_h.deep_symbolize_keys
    end

    def busy?
      BUSY.include?(status)
    end

    # No job has reported for a long time, for example because the worker was lost.
    def stalled?
      busy? && updated_at < STALLED_AFTER.ago
    end

    def ready_to_plant?
      previewed? && report_data[:errors].blank?
    end

    def retryable?
      (failed? || stalled?) && storage_key.present?
    end

    def fail!(reason, report: nil)
      update!({ status: 'failed', failure_reason: reason, report: report&.as_json }.compact)
    end

    def discard_archive!
      return if storage_key.blank?

      BetterTogether::Seeds::PacketStore.delete(self)
      update!(storage_key: nil)
    end

    def cancel!
      discard_archive!
      update!(status: 'cancelled')
    end
  end
end
