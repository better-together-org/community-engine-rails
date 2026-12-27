# frozen_string_literal: true

module BetterTogether
  module ApiContract
    # Parameters and request body of a resource operation. The including class provides `schema`,
    # `component_name` and `ref`.
    module ParameterList
      private

      def request_relationships(action)
        names = schema.writable_relationships(action)
        return { 'type' => 'object' } if names.empty?

        { 'type' => 'object', 'properties' => names.sort.to_h { |name| [name, ref('Relationship')] } }
      end

      # The limiters answer 503 with an empty body, so none is described.
      def rate_limit_refusal
        { 'description' => 'Too many requests; wait the number of seconds in Retry-After and try again' }
      end

      # Top-level members the controller reads beside `data`.
      def with_request_fields(definition)
        definition.merge('properties' => definition['properties'].merge(schema.settings.fetch('request_fields', {})))
      end

      def request_body(action)
        return unless %w[create update].include?(action)

        { 'required' => true, 'content' => { ResourceOperations::JSONAPI_TYPE => { 'schema' => ref("#{component_name}#{action.camelize}") } } }
      end

      def parameters(action, path)
        list = path.scan(/\{(\w+)\}/).flatten.map { |name| parameter(name, 'path', { 'type' => 'string' }, true) }
        list += collection_parameters if action == 'index'
        list << parameter('include', 'query', { 'type' => 'string' }) if %w[index show].include?(action)
        list.presence
      end

      def collection_parameters
        schema.filters.map { |f| parameter("filter[#{f}]", 'query', { 'type' => 'string' }) } +
          [parameter('page[number]', 'query', { 'type' => 'integer', 'minimum' => 1 }),
           parameter('page[size]', 'query', { 'type' => 'integer', 'minimum' => 1, 'maximum' => 100 }),
           parameter('sort', 'query', { 'type' => 'string' })]
      end

      def parameter(name, place, definition, required = false) # rubocop:disable Style/OptionalBooleanParameter
        { 'name' => name, 'in' => place, 'required' => required, 'schema' => definition }
      end
    end
  end
end
