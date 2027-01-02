# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # The polygons of some alerts as GeoJSON, with what the map needs to colour and
    # name them. The most serious comes last, so it is drawn on top.
    class AreaCollection
      # About 500 m, enough for a regional map and far smaller than the source polygons.
      GEOMETRY_SQL = 'ST_AsGeoJSON(ST_SimplifyPreserveTopology(area::geometry, 0.005), 5)'

      def initialize(alerts)
        @alerts = alerts
      end

      def as_json(*)
        shapes = Alert.where(id: @alerts.map(&:id)).where.not(area: nil).pluck(:id, Arel.sql(GEOMETRY_SQL)).to_h
        features = @alerts.sort_by { |alert| alert.level.rank }.filter_map do |alert|
          feature(alert, shapes[alert.id]) if shapes[alert.id]
        end
        { type: 'FeatureCollection', features: }
      end

      private

      def feature(alert, geometry)
        level = alert.level
        { type: 'Feature', id: alert.id, geometry: JSON.parse(geometry),
          properties: { title: alert.text(:title), area: alert.text(:area_name), lang: alert.text_language,
                        level: level.label, colour: level.colour } }
      end
    end
  end
end
