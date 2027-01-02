# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Plants a confirmed packet in the background. Planting is one transaction, so a run cut short by a restart
    # leaves nothing behind and the requeued job starts again. The archive is removed once it has been planted.
    class PlantJob < ApplicationJob
      CHANGED_PACKET = 'the stored packet is not the one that was previewed; check it again'

      queue_as :default

      def perform(import_id)
        import = SeedImport.find_by(id: import_id)
        import&.with_run_lock { run(import.reload) }
      end

      private

      def run(import)
        return import.discard_archive! if import.completed?
        return unless import.queued? || import.planting?

        ImportProgress.clear(import) # a rerun must not show the last run's count
        import.update!(status: 'planting', failure_reason: nil)
        record(import, Current.set(platform: import.platform) { plant(import) })
      rescue PacketArchive::Rejected, ArgumentError => e
        import.fail!(e.message)
      rescue StandardError => e
        import.fail!(e.class.name) # the detail stays in the job's error report
        raise
      end

      def plant(import)
        PacketStore.with_local_copy(import) do |path|
          ensure_previewed_packet!(import, path)
          Plant.call(path:, platform: import.platform, apply: true, planted_by: import.confirmer,
                     on_progress: ImportProgress.new(import))
        end
      end

      def ensure_previewed_packet!(import, path)
        return if import.report_data[:packet_sha256] == Digest::SHA256.file(path).hexdigest

        raise PacketArchive::Rejected, CHANGED_PACKET
      end

      def record(import, report)
        summary = report.slice(:created, :updated, :unchanged, :skipped_edited, :errors)
        return import.fail!(nil, report: summary) if report[:errors].present?

        import.update!(status: 'completed', report: SeedImport.storable_report(summary))
        import.discard_archive!
      end
    end
  end
end
