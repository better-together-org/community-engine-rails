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

      def current_alerts(now: Time.current)
        alerts = source.alerts.current(now)
        return alerts.where(predicate('jsonb_exists_any(area_codes, ARRAY[?]::text[])', area_codes)) if area_codes.any?
        return alerts.none unless point

        alerts.where(predicate('ST_Intersects(area, ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography)', point.x, point.y))
      end

      # Alerts with no polygon cannot be matched by point.
      def blind_spot?(now: Time.current)
        area_codes.empty? && source.alerts.current(now).where(area: nil).exists?
      end

      private

      # Arel has no node for these PostgreSQL predicates; every value is bound.
      def predicate(fragment, *values)
        Arel.sql(self.class.sanitize_sql_array([fragment, *values]))
      end
    end
  end
end
