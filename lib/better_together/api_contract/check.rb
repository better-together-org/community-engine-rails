# frozen_string_literal: true

module BetterTogether
  module ApiContract
    # Every routed operation is documented, listed as a gap or excluded with a reason, and nothing else is.
    class Check
      def initialize(config = Config.new, inventory = Inventory.new, document = Document.new(config, inventory))
        @config = config
        @inventory = inventory
        @document = document
      end

      def problems
        documented = @document.operation_keys

        unaccounted(documented) + report(documented - routed, 'documented but not routed') +
          report(set_aside - routed, 'listed in gaps.yml or excluded.yml but not routed') +
          report(documented & set_aside, 'documented, so remove it from gaps.yml or excluded.yml')
      end

      private

      def routed
        @routed ||= @inventory.operations.map(&:key)
      end

      def set_aside
        @config.gaps + @config.excluded.keys
      end

      def unaccounted(documented)
        report(routed - documented - set_aside, 'routed but not documented')
      end

      def report(keys, message)
        keys.map { |key| "#{key}: #{message}" }
      end
    end
  end
end
