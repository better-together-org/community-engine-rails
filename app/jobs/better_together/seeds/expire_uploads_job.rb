# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Removes packet archives, finished or not, that have sat in storage for a week.
    class ExpireUploadsJob < ApplicationJob
      queue_as :maintenance

      KEEP_FOR = 7.days

      def perform
        SeedImport.where.not(storage_key: nil).where(updated_at: ...KEEP_FOR.ago).find_each { |import| expire(import) }
      end

      private

      # An import a worker still holds is left alone; one failure does not stop the others.
      def expire(import)
        Current.set(platform: import.platform) do
          import.with_run_lock { release(import.reload) }
        end
      rescue StandardError => e
        Rails.logger.error("SeedImport #{import.id}: not expired: #{e.class}: #{e.message}")
      end

      def release(import)
        return if import.updated_at > KEEP_FOR.ago # picked up again while this job was looking

        if import.completed? || import.failed? || import.cancelled?
          import.discard_archive!
        else
          import.cancel!
        end
      end
    end
  end
end
