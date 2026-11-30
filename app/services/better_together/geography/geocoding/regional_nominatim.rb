# frozen_string_literal: true

require 'geocoder/lookups/nominatim'

module BetterTogether
  module Geography
    module Geocoding
      # A Nominatim lookup scoped to one regional override. Its settings live on the instance, so
      # nothing global changes and the gem's own cache is never used (see Resolver for the
      # HMAC-keyed cache).
      class RegionalNominatim < Geocoder::Lookup::Nominatim
        def initialize(override)
          @override = override
          super()
        end

        private

        def configuration
          # Geocoder reads lookup settings by method name, which OpenStruct provides.
          # rubocop:disable-next Style/OpenStructUse
          @configuration ||= OpenStruct.new(
            Geocoder.config_for_lookup(:nominatim).to_h.merge(
              host: @override.host, use_https: @override.use_https, timeout: @override.timeout,
              http_headers: Geocoder.config.http_headers.to_h.merge(@override.http_headers),
              cache: nil, cache_options: {}, always_raise: :all
            )
          )
        end

        def result_class
          Geocoder::Result::Nominatim
        end

        def configure_ssl!(client)
          client.ca_file = @override.ca_file if @override.ca_file
        end
      end
    end
  end
end
