# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Says a source covers a settlement. With area codes, alerts match by code;
    # without them, by the settlement point falling inside the alert polygon.
    class Coverage < ApplicationRecord
      belongs_to :source, class_name: 'BetterTogether::HazardAlerts::Source', inverse_of: :coverages
      belongs_to :settlement, class_name: 'BetterTogether::Geography::Settlement'

      validates :settlement_id, uniqueness: { scope: :source_id }

      def self.extra_permitted_attributes
        super + [:source_id, :settlement_id, { area_codes: [] }]
      end

      def point
        settlement&.space&.to_rgeo_point
      end

      # False when nothing can place an alert here, so "no alerts" would be a guess.
      def matchable?
        area_codes.any? || point.present?
      end

      # False when "no alerts" cannot be trusted here even with a fresh source.
      def placeable?(now: Time.current)
        matchable? && !blind_spot?(now:)
      end

      # An alert that carries no codes is matched by its polygon even when the coverage uses codes.
      def current_alerts(now: Time.current)
        alerts = source.alerts.current(now)
        return by_point(alerts) if area_codes.empty?

        by_code = alerts.where(predicate('jsonb_exists_any(area_codes, ARRAY[?]::text[])', area_codes))
        by_code.or(by_point(uncoded(alerts)))
      end

      # Current alerts that nothing here can place, so their absence from the page proves nothing.
      def blind_spot?(now: Time.current)
        alerts = source.alerts.current(now)
        return alerts.where(area: nil).exists? if area_codes.empty?

        unplaced = uncoded(alerts)
        point ? unplaced.where(area: nil).exists? : unplaced.exists?
      end

      private

      # where(area_codes: []) would compile to "match nothing".
      def uncoded(alerts)
        alerts.where(predicate("area_codes = '[]'::jsonb"))
      end

      def by_point(alerts)
        return alerts.none unless point

        alerts.where(predicate('ST_Intersects(area, ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography)', point.x, point.y))
      end

      # Arel has no node for these PostgreSQL predicates; every value is bound.
      def predicate(fragment, *values)
        Arel.sql(self.class.sanitize_sql_array([fragment, *values]))
      end
    end
  end
end
