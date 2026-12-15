# frozen_string_literal: true

# Namespace for the host-level geocoding configuration below.
module BetterTogether
  # Host-level geocoding configuration. With nothing configured geocoding behaves exactly as
  # the global Geocoder config dictates; regional overrides only add routing on top.
  #
  #   BetterTogether.geocoding.regional_override(
  #     label: 'atlantic', countries: %w[CA], regions: ['Newfoundland and Labrador'],
  #     host: 'nominatim.internal', use_https: true, ca_file: '/etc/ssl/internal-ca.pem'
  #   )
  module Geocoding
    # One regional routing rule.
    RegionalOverride = Struct.new(
      :label, :countries, :regions, :host, :use_https, :ca_file, :timeout, :http_headers,
      :fallback, :fallback_non_public, :cache_ttl,
      keyword_init: true
    )

    # Registry of regional overrides.
    class Configuration
      FALLBACKS = %i[default none].freeze

      def initialize
        @overrides = []
      end

      attr_reader :overrides

      # rubocop:disable-next Metrics/ParameterLists
      def regional_override(label:, host:, countries: [], regions: [], lookup: :nominatim, use_https: true,
                            ca_file: nil, timeout: 5, http_headers: {}, fallback: :default,
                            fallback_non_public: false, cache_ttl: 30.days)
        validate!(label:, lookup:, fallback:, places: Array(countries) + Array(regions))

        @overrides.reject! { |o| o.label == label.to_s }
        @overrides << RegionalOverride.new(
          label: label.to_s, countries: Array(countries), regions: Array(regions), host:, use_https:,
          ca_file:, timeout:, http_headers:, fallback:, fallback_non_public:, cache_ttl:
        ).freeze
      end

      def reset!
        @overrides.clear
      end

      private

      def validate!(label:, lookup:, fallback:, places:)
        raise ArgumentError, "unsupported lookup #{lookup.inspect}" unless lookup == :nominatim
        raise ArgumentError, "fallback must be one of #{FALLBACKS.inspect}" unless FALLBACKS.include?(fallback)
        raise ArgumentError, 'label is required' if label.to_s.strip.empty?
        raise ArgumentError, 'give countries or regions' if places.empty?
      end
    end
  end

  class << self
    def geocoding
      @geocoding ||= Geocoding::Configuration.new
    end
  end
end
