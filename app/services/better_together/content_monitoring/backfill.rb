# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # Checks what was written before the checks were set up. Run by the server operator only: against the
    # platform's watch list, and against its provider too only when asked, under the same consent rules.
    module Backfill
      def self.call(platform:, provider: false)
        ::Current.set(platform:) do
          models.sum do |model|
            model.where(platform_id: platform.id).find_each.count do |record|
              BetterTogether::ContentMonitoring.check(record, local_only: !provider)
              true
            end
          end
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
