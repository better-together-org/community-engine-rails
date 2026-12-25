# frozen_string_literal: true

module BetterTogether
  module Api
    # The MCP tools of this application, host and extension tools included, as the public reference shows them.
    class McpToolCatalog
      Argument = Struct.new(:name, :type, :required, :description)
      Tool = Struct.new(:name, :description, :tier, :arguments)

      TIERS = %w[public authenticated admin].freeze

      def tools
        tool_classes.map { |klass| tool(klass) }.sort_by { |tool| [TIERS.index(tool.tier), tool.name] }
      end

      private

      def tool_classes
        # Tools register by subclassing, so they must all be loaded before they can be listed.
        Rails.application.eager_load! unless Rails.application.config.eager_load
        # Keyed by name as the server's registry is, so an override replaces the tool it shadows.
        BetterTogether::Mcp::ApplicationTool.descendants.select(&:name).index_by(&:tool_name).values
      end

      def tool(klass)
        Tool.new(klass.tool_name, klass.description, tier(klass.tags), arguments(klass.input_schema_to_json))
      end

      # The same rule as the server's tool filter: untagged tools need sign-in.
      def tier(tags)
        return 'admin' if tags.include?(:admin)

        tags.include?(:public) ? 'public' : 'authenticated'
      end

      def arguments(schema)
        return [] unless schema

        required = Array(schema[:required]).map(&:to_s)
        schema.fetch(:properties, {}).map do |name, property|
          Argument.new(name.to_s, Array(property[:type]).join(', '), required.include?(name.to_s), property[:description])
        end
      end
    end
  end
end
