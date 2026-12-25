# frozen_string_literal: true

module BetterTogether
  module ApiContract
    # The schemas and CRUD operations of one JSON:API resource.
    class ResourceOperations
      JSONAPI_TYPE = 'application/vnd.api+json'
      SUCCESS = { 'index' => '200', 'show' => '200', 'create' => '201', 'update' => '200', 'destroy' => '204' }.freeze
      SUMMARY = { 'index' => 'List', 'show' => 'Get', 'create' => 'Create', 'update' => 'Update', 'destroy' => 'Delete' }.freeze

      attr_reader :schema

      def initialize(schema)
        @schema = schema
      end

      def components
        name = component_name
        { "#{name}Attributes" => object(attribute_properties(schema.readable_attributes, :read)),
          "#{name}Resource" => resource_object(name),
          "#{name}Create" => request_object(schema.creatable_attributes, false),
          "#{name}Update" => request_object(schema.updatable_attributes, true) }
      end

      def operation(action, path)
        settings = schema.settings
        {
          'tags' => [settings.fetch('tag')],
          'summary' => settings.dig('summaries', action) || "#{SUMMARY.fetch(action)} #{schema.type.tr('_', ' ')}",
          'operationId' => "#{action}_#{schema.name}",
          'security' => security(action),
          'parameters' => parameters(action, path),
          'requestBody' => request_body(action),
          'responses' => responses(action)
        }.compact
      end

      private

      def component_name
        schema.type.camelize.singularize
      end

      def attribute_properties(attributes, direction)
        attributes.sort.to_h { |attribute| [attribute, schema.property(attribute, direction)] }
      end

      def object(properties, required = [])
        definition = { 'type' => 'object', 'additionalProperties' => false, 'properties' => properties }
        required.empty? ? definition : definition.merge('required' => required)
      end

      def resource_object(name)
        properties = {
          'id' => { 'type' => 'string' }, 'type' => { 'const' => schema.type },
          'links' => { 'type' => 'object' }, 'attributes' => ref("#{name}Attributes")
        }
        if schema.relationships.any?
          properties['relationships'] = object(schema.relationships.keys.sort.to_h { |k| [k, ref('Relationship')] })
        end
        object(properties, %w[id type])
      end

      def request_object(attributes, with_id)
        data = { 'type' => { 'const' => schema.type },
                 'attributes' => object(attribute_properties(attributes, :write)),
                 'relationships' => { 'type' => 'object' } }
        data['id'] = { 'type' => 'string' } if with_id
        object({ 'data' => object(data, with_id ? %w[type id] : %w[type]) }, %w[data])
      end

      def ref(name)
        { '$ref' => "#/components/schemas/#{name}" }
      end

      def security(action)
        Array(schema.settings['public']).include?(action) ? [] : [{ 'bearer_auth' => [] }, { 'oauth2' => scopes(action) }]
      end

      def scopes(action)
        controller = "better_together/api/v1/#{schema.name}_controller".camelize.constantize
        controller.required_scopes_for_action(action).map(&:to_s).sort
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

      def request_body(action)
        return unless %w[create update].include?(action)

        { 'required' => true, 'content' => { JSONAPI_TYPE => { 'schema' => ref("#{component_name}#{action.camelize}") } } }
      end

      def responses(action)
        statuses = { SUCCESS.fetch(action) => success(action) }
        statuses['401'] = { '$ref' => '#/components/responses/Unauthorized' } unless Array(schema.settings['public']).include?(action)
        statuses['404'] = { '$ref' => '#/components/responses/NotFound' } unless action == 'index'
        statuses['422'] = { '$ref' => '#/components/responses/Invalid' } if %w[create update].include?(action)
        statuses['default'] = { '$ref' => '#/components/responses/Error' }
        statuses.sort.to_h
      end

      def success(action)
        return { 'description' => 'Deleted' } if action == 'destroy'

        resource = ref("#{component_name}Resource")
        data = action == 'index' ? { 'type' => 'array', 'items' => resource } : resource
        body = { 'data' => data, 'included' => { 'type' => 'array' }, 'links' => { 'type' => 'object' },
                 'meta' => { 'type' => 'object' } }
        { 'description' => 'Success', 'content' => { JSONAPI_TYPE => { 'schema' => object(body, %w[data]) } } }
      end
    end
  end
end
