# frozen_string_literal: true

module BetterTogether
  module Geography
    module Geocoding
      # Decides which geocoder answers for a record and returns one Resolution. With no regional
      # override matching it does exactly what the job did before: geocodable.geocode, then one
      # Geocoder.search for the raw result.
      class Resolver
        EVENT = 'geocoding.better_together'
        DEFAULT_LABEL = 'default'
        NETWORK_ERRORS = [
          Geocoder::Error, Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError, EOFError
        ].freeze

        # coordinates: [lat, lon] or nil; result: raw provider hash or nil; geocoder: label;
        # outcome: :resolved, :no_match, :fallback_resolved or :failed.
        Resolution = Struct.new(:coordinates, :result, :geocoder, :outcome, keyword_init: true)

        def self.call(geocodable, config: BetterTogether.geocoding)
          new(geocodable, config).call
        end

        def initialize(geocodable, config)
          @geocodable = geocodable
          @config = config
        end

        def call
          override = matching_override
          resolution = override ? regional(override) : default
          instrument(resolution)
          resolution
        end

        private

        def query
          @geocodable.geocoding_string
        end

        def default
          coords = @geocodable.geocode
          result = coords && @geocodable.respond_to?(:space) ? Geocoder.search(query).first : nil
          Resolution.new(coordinates: coords, result: result&.data, geocoder: DEFAULT_LABEL,
                         outcome: coords ? :resolved : :no_match)
        end

        def regional(override)
          found = regional_search(override)
          return apply(found, override.label, :resolved) if found

          fall_back(override, :no_match)
        rescue *NETWORK_ERRORS => e
          Rails.logger.warn("Geocoding: #{override.label} failed (#{e.class})")
          raise e unless fallback_allowed?(override)

          fall_back(override, :failed)
        end

        def fall_back(override, reason)
          return Resolution.new(coordinates: nil, result: nil, geocoder: override.label, outcome: reason) unless
            fallback_allowed?(override)

          resolution = default
          resolution.outcome = :fallback_resolved if resolution.coordinates
          resolution
        end

        def fallback_allowed?(override)
          return false unless override.fallback == :default

          public_record? || override.fallback_non_public
        end

        def regional_search(override)
          data = cached(override) do
            RegionalNominatim.new(override).search(query).first&.data
          end
          data && data['lat'] && data['lon'] ? data : nil
        end

        # Keyed by an HMAC so the cache never holds address text, even in its keys.
        def cached(override, &)
          key = ['better_together/geocoding', override.label, OpenSSL::HMAC.hexdigest('SHA256', cache_secret, query)].join('/')
          Rails.cache.fetch(key, expires_in: override.cache_ttl, skip_nil: true, &)
        end

        def cache_secret
          Rails.application.key_generator.generate_key('better_together/geocoding/cache')
        end

        def apply(data, label, outcome)
          coords = [data['lat'].to_f, data['lon'].to_f]
          @geocodable.latitude, @geocodable.longitude = coords
          Resolution.new(coordinates: coords, result: data, geocoder: label, outcome: outcome)
        end

        def public_record?
          !@geocodable.respond_to?(:privacy) || @geocodable.privacy.to_s == 'public'
        end

        def matching_override
          country, region = place
          @config.overrides.find { |o| matches?(o, country, region) }
        end

        def matches?(override, country, region)
          return true if country && override.countries.any? { |c| same?(c, country) }

          region.present? && override.regions.any? { |r| same?(r, region) }
        end

        def place
          source = [@geocodable, @geocodable.try(:address)].compact.find { |s| s.respond_to?(:country_name) }
          return [nil, nil] unless source

          [source.country_name.presence, source.try(:state_province_name).presence]
        end

        def same?(left, right)
          normalize(left) == normalize(right)
        end

        def normalize(value)
          I18n.transliterate(value.to_s).downcase.gsub(/[^a-z0-9]+/, ' ').strip
        end

        # Never includes address text.
        def instrument(resolution)
          ActiveSupport::Notifications.instrument(
            EVENT, geocoder: resolution.geocoder, outcome: resolution.outcome,
                   geocodable_type: @geocodable.class.name, public: public_record?
          )
        end
      end
    end
  end
end
