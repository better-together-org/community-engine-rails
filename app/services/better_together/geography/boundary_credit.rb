# frozen_string_literal: true

module BetterTogether
  module Geography
    # The credit a drawn boundary owes its source. A boundary imported from OpenStreetMap records its object in the
    # space's `metadata['boundary_source']`. Pass `to_h` to `shared/_map` as `boundary_attribution`. Hosts with other
    # sources subclass this and return a Credit of their own.
    class BoundaryCredit
      # One short line wrapped in a single link: the source, then the licence in brackets.
      Credit = Struct.new(:attribution, :attribution_url, :licence, keyword_init: true) do
        def label
          licence.present? ? "#{attribution} (#{licence})" : attribution
        end

        def to_h
          { attribution: label, attribution_url: }
        end
      end

      OSM_LICENCE = 'ODbL'
      OSM_TYPES = %w[node way relation].freeze

      class << self
        # Nil when the source is unknown, so nothing is credited that is not recorded.
        def for_space(space)
          source = space&.metadata&.dig('boundary_source')
          return unless space&.boundary.present? && osm_source?(source)

          Credit.new(attribution: I18n.t('better_together.geography.boundary_credit.openstreetmap'),
                     attribution_url: osm_url(source), licence: OSM_LICENCE)
        end

        private

        def osm_source?(source)
          source.is_a?(Hash) && source['osm_id'].present? && OSM_TYPES.include?(source['osm_type'].to_s)
        end

        def osm_url(source)
          "https://www.openstreetmap.org/#{source['osm_type']}/#{Integer(source['osm_id'].to_s, 10)}"
        rescue ArgumentError, TypeError
          'https://www.openstreetmap.org/copyright'
        end
      end
    end
  end
end
