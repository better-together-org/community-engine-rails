# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Records how far an import has got and pushes it to open wizard pages. Planting is one transaction, so
    # progress is kept in the cache and sent over the cable rather than written to the import's row.
    class ImportProgress
      INTERVAL = 1.0

      def self.read(import)
        Rails.cache.read(key(import))
      end

      def self.key(import)
        "better_together/seed_import/#{import.id}/progress"
      end

      def initialize(import)
        @import = import
        @sent_at = nil
      end

      def call(done, total)
        now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        return if @sent_at && done < total && now - @sent_at < INTERVAL

        @sent_at = now
        publish(done:, total:)
      end

      private

      def publish(progress)
        Rails.cache.write(self.class.key(@import), progress, expires_in: 1.day)
        content = "#{progress[:done]} / #{progress[:total]}"
        Turbo::StreamsChannel.broadcast_update_to(@import.platform, :seed_import,
                                                  target: 'seed-import-progress-count', content:)
      rescue StandardError => e
        # Progress is a convenience: losing it must never fail the import.
        Rails.logger.warn("SeedImport #{@import.id}: progress not sent: #{e.class}: #{e.message}")
      end
    end
  end
end
