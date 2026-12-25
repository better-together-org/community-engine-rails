# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Verifies a stored packet and plans it against its platform without writing anything.
    class PreviewJob < ApplicationJob
      queue_as :default

      def perform(import_id)
        import = SeedImport.find_by(id: import_id)
        return unless import && (import.staged? || import.previewing?)

        import.update!(status: 'previewing', failure_reason: nil)
        report = Current.set(platform: import.platform) { plan(import) }
        import.update!(status: 'previewed', report: report.as_json)
      rescue PacketArchive::Rejected, ArgumentError, KeyError, Psych::Exception, Zlib::Error => e
        import.fail!(e.message)
        import.discard_archive!
      rescue StandardError => e
        import&.fail!(e.message)
        raise
      end

      private

      def plan(import)
        PacketStore.with_local_copy(import) { |path| Plant.call(path:, platform: import.platform, apply: false) }
      end
    end
  end
end
