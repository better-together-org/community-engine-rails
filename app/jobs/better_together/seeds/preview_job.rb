# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Verifies a stored packet and plans it against its platform without writing anything.
    class PreviewJob < ApplicationJob
      queue_as :default

      def perform(import_id)
        import = SeedImport.find_by(id: import_id)
        import&.with_run_lock { run(import.reload) }
      end

      private

      def run(import)
        return unless import.staged? || import.previewing?

        import.update!(status: 'previewing', failure_reason: nil)
        report = Current.set(platform: import.platform) { plan(import) }
        import.update!(status: 'previewed', report: SeedImport.storable_report(report))
      rescue PacketArchive::Rejected, ArgumentError, KeyError, Psych::Exception, Zlib::Error => e
        import.fail!(e.message)
        import.discard_archive!
      rescue StandardError => e
        import.fail!(e.class.name) # the detail stays in the job's error report
        raise
      end

      # The digest ties the plant to these exact bytes.
      def plan(import)
        PacketStore.with_local_copy(import) do |path|
          Plant.call(path:, platform: import.platform, apply: false)
               .merge(packet_sha256: Digest::SHA256.file(path).hexdigest)
        end
      end
    end
  end
end
