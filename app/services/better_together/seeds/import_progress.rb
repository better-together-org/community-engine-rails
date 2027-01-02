# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Records how far an import has got and pushes it to open wizard pages. Planting is one transaction, so
    # progress is kept in the cache and sent over the cable rather than written to the import's row.
    class ImportProgress
      INTERVAL = 1.0

      SLOW = 0.5
      FAILURE_LIMIT = 3

      # Needs a cache shared by web and worker processes for a reload to show the count; without one the count
      # returns with the next signal.
      def self.read(import)
        Rails.cache.read(key(import))
      end

      def self.clear(import)
        Rails.cache.delete(key(import))
      rescue StandardError => e
        Rails.logger.warn("SeedImport #{import.id}: progress not cleared: #{e.class}: #{e.message}")
      end

      def self.key(import)
        "better_together/seed_import/#{import.id}/progress"
      end

      def initialize(import)
        @import = import
        @sent_at = nil
        @strikes = 0
      end

      def call(done, total)
        return if @strikes >= FAILURE_LIMIT
        return if @sent_at && done < total && clock - @sent_at < INTERVAL

        started = clock
        sent = publish(done:, total:)
        @sent_at = clock
        # Only consecutive failures or slow sends count, each call once.
        @strikes = sent && @sent_at - started <= SLOW ? 0 : @strikes + 1
      end

      private

      def clock
        Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end

      def publish(progress)
        Rails.cache.write(self.class.key(@import), progress, expires_in: 1.day)
        content = "#{progress[:done]} / #{progress[:total]}"
        Turbo::StreamsChannel.broadcast_update_to(*BetterTogether::SeedImportChannel.broadcast_streamables(@import.platform),
                                                  target: 'seed-import-progress-count', content:)
        true
      rescue StandardError => e
        # Progress is a convenience: losing it must never fail the import, and a dead cable must not slow it.
        Rails.logger.warn("SeedImport #{@import.id}: progress not sent: #{e.class}: #{e.message}")
        false
      end
    end
  end
end
