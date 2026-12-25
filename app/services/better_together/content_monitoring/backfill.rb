# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # Checks what was written before the checks were set up. Run by the server operator only: against the
    # platform's watch list, and against its self-hosted provider too only when asked. A third party gets nothing
    # this way, since who last wrote the words is unknown. Nothing is held by the watch list.
    module Backfill
      # Returns how many records were checked and how many could not be.
      def self.call(platform:, provider: false)
        ::Current.set(platform:) do
          results = models.flat_map do |model|
            model.where(platform_id: platform.id).find_each.map do |record|
              BetterTogether::ContentMonitoring.check(record, existing: true, skip_provider: !provider)
            end
          end
          { checked: results.count { |result| result != false }, failed: results.count(false) }
        end
      end

      def self.models
        BetterTogether::Monitorable.included_in_models.select do |model|
          model.column_names.include?('platform_id') && !model.superclass.include?(BetterTogether::Monitorable)
        end
      end
    end
  end
end
