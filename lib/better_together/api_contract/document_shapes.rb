# frozen_string_literal: true

module BetterTogether
  module ApiContract
    # Reading the OpenAPI shapes that the breaking-change check compares.
    module DocumentShapes
      private

      # No requirement at all, or an empty one among the alternatives.
      def anonymous?(operation)
        requirements = Array(operation['security'])
        requirements.empty? || requirements.include?({})
      end

      # `anyOf` a record or null: compare the record.
      def present_branch(schema)
        Array(schema['anyOf']).find { |branch| branch['type'] != 'null' && branch['properties'] } || schema
      end
    end
  end
end
