# frozen_string_literal: true

module BetterTogether
  module Geography
    module Geocoding
      # The records a geocoding string is built from: the geocodable itself, its address, and (for
      # events) the located place and that place's address. Used to judge privacy and region.
      class QuerySources
        def initialize(geocodable)
          @geocodable = geocodable
        end

        # Public only when every source record is public.
        def public?
          records.all? { |record| !record.respond_to?(:privacy) || record.privacy.to_s == 'public' }
        end

        # [country_name, state_province_name] from the first source that has an address.
        def place
          source = records.find { |record| record.respond_to?(:country_name) }
          return [nil, nil] unless source

          [source.country_name.presence, source.try(:state_province_name).presence]
        end

        private

        def records
          @records ||= begin
            placed = @geocodable.try(:location)
            target = placed.try(:location) if placed.respond_to?(:location)
            [@geocodable, @geocodable.try(:address), target, target.try(:address)].compact.uniq
          end
        end
      end
    end
  end
end
