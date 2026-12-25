# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Plants a confirmed packet in the background. Planting is one transaction, so a run cut short by a restart
    # leaves nothing behind and the requeued job starts again. The archive is removed once it has been planted.
    class PlantJob < ApplicationJob
      queue_as :default

      def perform(import_id)
        import = SeedImport.find_by(id: import_id)
        return unless import && (import.queued? || import.planting?)

        import.update!(status: 'planting', failure_reason: nil)
        record(import, Current.set(platform: import.platform) { plant(import) })
      rescue PacketArchive::Rejected, ArgumentError => e
        import.fail!(e.message)
      rescue StandardError => e
        import&.fail!(e.message)
        raise
      end

      private

      def plant(import)
        PacketStore.with_local_copy(import) do |path|
          Plant.call(path:, platform: import.platform, apply: true, planted_by: import.confirmer)
        end
      end

      def record(import, report)
        summary = report.slice(:created, :updated, :unchanged, :skipped_edited, :records, :errors)
        return import.fail!(nil, report: summary) if report[:errors].present?

        import.update!(status: 'completed', report: summary.as_json)
        import.discard_archive!
      end
    end
  end
end
