# frozen_string_literal: true

module BetterTogether
  module Weather
    # Creates the weather sources and locations a host lists in a YAML file. Idempotent: existing rows are left as
    # they are. A dry run (the default) only reports. Creating a location queues its first refresh and history
    # backfill, so apply only where the weather queue is being worked.
    class LoadLocations
      Result = Struct.new(:created, :existing, :missing_settlements, keyword_init: true)

      def initialize(config:, apply: false)
        @config = config
        @apply = apply
      end

      def call
        result = Result.new(created: [], existing: [], missing_settlements: [])
        @config.each { |identifier, source_config| load_source(identifier, source_config, result) }
        result
      end

      private

      def load_source(identifier, source_config, result)
        source = Source.find_by(identifier:) || build_source(identifier, source_config)
        source.save! if @apply && source.new_record?
        source_config.fetch('locations').each do |settlement_identifier, attributes|
          load_location(source, settlement_identifier, attributes, result)
        end
      end

      # Validated here so a dry run also reports an unknown adapter.
      def build_source(identifier, source_config)
        Source.new(identifier:, adapter_key: source_config.fetch('adapter'),
                   enabled: source_config.fetch('enabled', true),
                   config: source_config.fetch('config', {})).tap(&:validate!)
      end

      def load_location(source, settlement_identifier, attributes, result)
        settlement = BetterTogether::Geography::Settlement.find_by(identifier: settlement_identifier)
        return result.missing_settlements << settlement_identifier unless settlement

        label = "#{source.identifier}:#{settlement_identifier}"
        return result.existing << label if source.persisted? && source.locations.exists?(settlement:)

        result.created << label
        source.locations.create!(attributes.merge('settlement' => settlement)) if @apply
      end
    end
  end
end
