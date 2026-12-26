# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # One alert as its source currently reports it. Rows are written only by the
    # reconcile service; a row with ended_at is history awaiting retention.
    class Alert < ApplicationRecord
      AREA_SQL = 'ST_Multi(ST_CollectionExtract(ST_MakeValid(ST_GeomFromGeoJSON(?)), 3))::geography'

      belongs_to :source, class_name: 'BetterTogether::HazardAlerts::Source', inverse_of: :alerts

      validates :external_key, presence: true
      validates :external_key, uniqueness: { scope: :source_id, conditions: -> { where(ended_at: nil) } },
                               unless: :ended_at

      scope :open, -> { where(ended_at: nil) }
      # Open and not past the expiry the source gave.
      scope :current, lambda { |now = Time.current|
        open.where(expires_at: nil).or(open.where(arel_table[:expires_at].gt(now)))
      }

      # Lists never draw from the row, so they leave the polygon in the database.
      scope :without_area, -> { select(column_names - ['area']) }

      delegate :provider, to: :source

      # A source whose provider is no longer installed still shows its stored warnings.
      def level
        provider.level_scheme.fetch(level_key)
      rescue Registry::UnknownProvider
        LevelScheme::UNKNOWN
      end

      # The text in the reader's language when the source publishes it, else in its own.
      def text(field, locale: I18n.locale)
        texts.dig(text_language(locale), field.to_s)
      end

      def text_language(locale = I18n.locale)
        [locale.to_s, default_language].find { |language| texts.key?(language) } || texts.keys.first
      end

      # Replaces the stored polygon from a GeoJSON hash; nil clears it.
      def write_area!(geojson)
        row = self.class.where(id:)
        return row.update_all(area: nil) if geojson.blank?

        row.update_all(["area = #{AREA_SQL}", geojson.to_json])
        # A shape with no polygon in it is no area at all.
        row.where(Arel.sql('ST_IsEmpty(area::geometry)')).update_all(area: nil)
      end

      def current?(now = Time.current)
        ended_at.nil? && (expires_at.nil? || expires_at > now)
      end
    end
  end
end
