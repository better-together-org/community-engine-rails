# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    module Providers
      # Weather alerts from Environment and Climate Change Canada (MSC GeoMet). config
      # 'province' (for example "NL") narrows the feed. Levels are the colours ECCC
      # publishes; they are never derived from impact and confidence.
      class EnvironmentCanada < Base
        LEVELS = [
          ['red', 40, '#b30000', '#ffffff'],
          ['orange', 30, '#ff8c00', '#000000'],
          ['yellow', 20, '#ffd700', '#000000'],
          ['statement', 10, '#5a6268', '#ffffff']
        ].freeze
        SCHEME = LevelScheme.new(
          LEVELS.map do |key, rank, colour, text_colour|
            LevelScheme::Level.new(key:, rank:, label_key: "better_together.hazard_alerts.levels.#{key}",
                                   colour:, text_colour:)
          end
        )
        PROVINCES = %w[AB BC MB NB NL NS NT NU ON PE QC SK YT].freeze
        LICENCE_URL = 'https://eccc-msc.github.io/open-data/licence/readme_en/'
        OFFICIAL_URLS = { 'en' => 'https://weather.gc.ca/?layers=alert',
                          'fr' => 'https://meteo.gc.ca/?layers=alert' }.freeze

        def initialize(config = {}, client: EnvironmentCanada::Client.new)
          super(config)
          @client = client
        end

        def fetch(_scope)
          features, complete = @client.fetch(province:)
          alerts, unreadable = EnvironmentCanada::Parser.parse(features)
          Result.new(alerts:, complete:, unreadable:)
        end

        def level_scheme = SCHEME

        def config_error
          province
          nil
        rescue Error => e
          e.message
        end

        def display_name
          name = I18n.t('better_together.hazard_alerts.provider_names.environment_canada')
          code = config[:province].to_s.upcase
          PROVINCES.include?(code) ? "#{name} (#{code})" : name
        end

        def attribution = I18n.t('better_together.hazard_alerts.attribution.environment_canada')
        def licence_url = LICENCE_URL

        def official_url(locale = I18n.locale)
          OFFICIAL_URLS.fetch(locale.to_s, OFFICIAL_URLS['en'])
        end

        private

        # A filter the feed does not know matches nothing, which would read as "no alerts".
        # YAML turns an unquoted ON into true, so anything but a known code is refused.
        def province
          value = config[:province]
          return if value.nil? || value == ''

          code = value.to_s.upcase
          return code if PROVINCES.include?(code)

          raise Error, "Unknown province #{value.inspect}; quote it in YAML, for example \"NL\""
        end
      end
    end
  end
end
