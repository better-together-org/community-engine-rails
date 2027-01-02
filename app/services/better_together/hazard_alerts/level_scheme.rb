# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # A provider's ordered alert levels. Views take labels and colours from here and
    # never test for a provider or a colour name. A higher rank is more serious.
    class LevelScheme
      Level = Data.define(:key, :rank, :label_key, :colour, :text_colour) do
        def label = I18n.t(label_key)
        def unknown? = key == 'unknown'
      end

      # A level the provider did not declare is shown first, so it cannot be missed.
      UNKNOWN = Level.new(key: 'unknown', rank: 1_000, label_key: 'better_together.hazard_alerts.levels.unknown',
                          colour: '#495057', text_colour: '#ffffff')

      attr_reader :levels

      def initialize(levels)
        @levels = levels.sort_by { |level| -level.rank }.freeze
        @by_key = @levels.index_by(&:key)
      end

      def fetch(key)
        @by_key.fetch(key.to_s, UNKNOWN)
      end
    end
  end
end
