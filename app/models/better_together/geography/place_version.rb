# frozen_string_literal: true

module BetterTogether
  module Geography
    # The name and boundary a place (a region or settlement) had over a date range: the place keeps one record across
    # redistributions, amalgamations and renaming. An open +valid_to+ means still in force.
    class PlaceVersion < ApplicationRecord
      BOUNDARY_SQL = 'ST_Multi(ST_CollectionExtract(ST_MakeValid(ST_GeomFromGeoJSON(?)), 3))::geography'

      belongs_to :place, polymorphic: true

      validates :name, :authority, presence: true
      validates :valid_from, presence: true, uniqueness: { scope: %i[place_type place_id] }
      validate :valid_to_after_valid_from

      scope :on, lambda { |date|
        where(valid_from: ..date).merge(where(valid_to: nil).or(where(valid_to: date..)))
      }
      scope :current, -> { on(Time.zone.today) }
      scope :chronological, -> { order(:valid_from) }
      # Everything but the full-resolution boundary, for listings that only need names, dates and area.
      scope :without_boundary, -> { select(column_names - ['boundary']) }

      def in_force_on?(date)
        valid_from <= date && (valid_to.nil? || valid_to >= date)
      end

      # Sets the boundary from a GeoJSON geometry (hash or string), repaired to a valid multi polygon, and its area.
      def assign_boundary_from_geojson!(geometry)
        json = geometry.is_a?(String) ? geometry : geometry.to_json
        scope = self.class.where(id:)
        scope.update_all(["boundary = #{BOUNDARY_SQL}", json])
        scope.update_all('area_km2 = ST_Area(boundary) / 1000000.0')
        reload
      end

      private

      def valid_to_after_valid_from
        return if valid_to.blank? || valid_from.blank? || valid_to >= valid_from

        errors.add(:valid_to, :invalid)
      end
    end
  end
end
