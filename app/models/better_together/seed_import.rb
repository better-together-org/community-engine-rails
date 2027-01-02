# frozen_string_literal: true

module BetterTogether
  # One seed packet import into a platform, from upload to planting. The archive sits in private object storage,
  # outside Active Storage attachments, so web and worker processes can both read it and it counts against no quota.
  class SeedImport < BetterTogether::PlatformRecord
    BUSY = %w[staged previewing queued planting].freeze
    STARTED = %w[previewing planting].freeze
    STALLED_AFTER = 1.hour
    REQUEUE_GRACE = 2.minutes
    REPORTED_PROBLEMS = 100
    # What the jobs store for an error nobody wrote a message for.
    CLASS_NAME = /\A(?:[A-Z]\w*::)*[A-Z]\w*(?:Error|Exception|::\w+)\z/
    LOCK_SPACE = "hashtext('better_together_seed_import')"

    belongs_to :confirmer, class_name: 'BetterTogether::Person', optional: true

    enum :status, {
      uploading: 'uploading', staged: 'staged', previewing: 'previewing', previewed: 'previewed', queued: 'queued',
      planting: 'planting', completed: 'completed', failed: 'failed', cancelled: 'cancelled'
    }, default: :staged, validate: true

    scope :latest_first, -> { order(created_at: :desc) }

    # The archive can hold personal data, so it never outlives its row; a failed delete stops the destroy.
    before_destroy { BetterTogether::Seeds::PacketStore.delete(self) if storage_key.present? }
    after_commit :announce_status, if: :saved_change_to_status?

    # An unfinished upload is current only when there is nothing else, so it never hides a checked packet.
    def self.current_for(platform)
      rows = for_platform(platform).where.not(status: 'cancelled').latest_first
      rows.where.not(status: 'uploading').first || rows.first
    end

    def self.open_upload_for(platform)
      for_platform(platform).uploading.latest_first.first
    end

    # The wizard reads counts and the first few problems, so the per-record list of a large packet is not kept.
    def self.storable_report(report)
      problems = report.slice(:errors, :warnings).transform_values { |list| list.first(REPORTED_PROBLEMS) }

      report.except(:records).merge(problems).as_json
    end

    def report_data
      report.to_h.deep_symbolize_keys
    end

    def busy?
      BUSY.include?(status)
    end

    # Nothing is working on it: a started job no longer holds its lock, or a waiting one was never picked up.
    # Age alone says nothing about a long import.
    def stalled?
      return false unless busy? && updated_at < (STARTED.include?(status) ? REQUEUE_GRACE : STALLED_AFTER).ago

      !running?
    end

    def live?
      busy? && !stalled?
    end

    # Yields while holding this import's session lock, which a killed worker loses with its connection.
    # Returns false without yielding when another session is already working on it.
    def with_run_lock
      self.class.connection_pool.with_connection do |connection|
        next false unless connection.select_value("SELECT pg_try_advisory_lock(#{lock_key(connection)})")

        begin
          yield
          true
        ensure
          connection.select_value("SELECT pg_advisory_unlock(#{lock_key(connection)})")
        end
      end
    end

    def running?
      self.class.connection_pool.with_connection do |connection|
        connection.select_value(<<~SQL.squish)
          SELECT EXISTS (SELECT 1 FROM pg_locks WHERE locktype = 'advisory' AND objsubid = 2 AND granted
            AND database = (SELECT oid FROM pg_database WHERE datname = current_database())
            AND classid = #{LOCK_SPACE}::oid AND objid = hashtext(#{connection.quote(id)})::oid)
        SQL
      end
    end

    def ready_to_plant?
      previewed? && report_data[:errors].blank?
    end

    def retryable?
      (failed? || stalled?) && storage_key.present?
    end

    # The stored reason as a message key to translate, with the English detail of a rejected packet.
    def failure_explanation
      case failure_reason
      when nil, '' then nil
      when 'ActiveStorage::FileNotFoundError' then [:archive_missing, nil]
      when CLASS_NAME then [:unexpected, nil]
      when BetterTogether::Seeds::PacketStore::OVERSIZE then [:packet_oversize, nil]
      when BetterTogether::Seeds::PlantJob::CHANGED_PACKET then [:packet_changed, nil]
      else [:rejected, failure_reason]
      end
    end

    def fail!(reason, report: nil)
      return if completed?

      update!({ status: 'failed', failure_reason: reason, report: report && self.class.storable_report(report) }.compact)
    end

    def discard_archive!
      return if storage_key.blank?

      BetterTogether::Seeds::PacketStore.delete(self)
      update!(storage_key: nil)
    rescue StandardError => e
      # The import's outcome stands; the next upload or continue on this platform tries the archive again.
      Rails.logger.error("SeedImport #{id}: archive not deleted: #{e.class}: #{e.message}")
    end

    def cancel!
      discard_archive!
      update!(status: 'cancelled')
    end

    private

    # Tells open wizard pages to reload. The signal carries no data: each page fetches its state with its own
    # authorization.
    def announce_status
      Turbo::StreamsChannel.broadcast_refresh_to(*BetterTogether::SeedImportChannel.broadcast_streamables(platform))
    rescue StandardError => e
      Rails.logger.warn("SeedImport #{id}: status not sent: #{e.class}: #{e.message}")
    end

    def lock_key(connection)
      "#{LOCK_SPACE}, hashtext(#{connection.quote(id)})"
    end
  end
end
