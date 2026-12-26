# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Creates the sources and coverages a host lists in YAML. Add-only: existing rows keep their
    # values, except that blank area codes are filled. A dry run (the default) only reports.
    class LoadSources
      Result = Struct.new(:created, :updated, :existing, :missing_settlements)

      def initialize(config:, apply: false)
        @config = config
        @apply = apply
      end

      def call
        @result = Result.new([], [], [], [])
        (@config || {}).each { |identifier, attributes| load_source(identifier, attributes) }
        @result
      end

      private

      def load_source(identifier, attributes)
        source = Source.find_by(identifier:) || add_source(identifier, attributes)
        (attributes['coverages'] || {}).each do |settlement_identifier, coverage|
          load_coverage(source, settlement_identifier, Array(coverage.to_h['area_codes']).map(&:to_s))
        end
      end

      def add_source(identifier, attributes)
        @result.created << identifier
        build_source(identifier, attributes).tap { |source| source.save! if @apply }
      end

      # Validated here so a dry run also reports an unknown provider.
      def build_source(identifier, attributes)
        Source.new(identifier:, provider_key: attributes.fetch('provider'),
                   enabled: attributes.fetch('enabled', true),
                   config: attributes.fetch('config', {})).tap(&:validate!)
      end

      def load_coverage(source, settlement_identifier, area_codes)
        settlement = BetterTogether::Geography::Settlement.find_by(identifier: settlement_identifier)
        return @result.missing_settlements << settlement_identifier unless settlement

        label = "#{source.identifier}:#{settlement_identifier}"
        coverage = source.persisted? && source.coverages.find_by(settlement:)
        return fill_codes(coverage, area_codes, label) if coverage

        @result.created << label
        source.coverages.create!(settlement:, area_codes:) if @apply
      end

      def fill_codes(coverage, area_codes, label)
        return @result.existing << label if coverage.area_codes.any? || area_codes.empty?

        @result.updated << label
        coverage.update!(area_codes:) if @apply
      end
    end
  end
end
