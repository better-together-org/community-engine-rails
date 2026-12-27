# frozen_string_literal: true

module BetterTogether
  module ApiContract
    # The schemas and CRUD operations of one JSON:API resource.
    class ResourceOperations
      include ParameterList

      JSONAPI_TYPE = 'application/vnd.api+json'
      SUCCESS = { 'index' => '200', 'show' => '200', 'create' => '201', 'update' => '200', 'destroy' => '204' }.freeze
      SUMMARY = { 'index' => 'List', 'show' => 'Get', 'create' => 'Create', 'update' => 'Update', 'destroy' => 'Delete' }.freeze

      # Set by the server, whatever the resource's writable fields say.
      TIMESTAMPS = %w[created_at updated_at].freeze

      attr_reader :schema

      def initialize(schema)
        @schema = schema
      end

      def components
        name = component_name
        { "#{name}Attributes" => object(attribute_properties(schema.readable_attributes, :read)),
          "#{name}Resource" => resource_object(name),
          "#{name}Create" => with_request_fields(request_object(writable(schema.creatable_attributes), false)),
          "#{name}Update" => request_object(writable(schema.updatable_attributes), true) }
      end

      def operation(action, path)
        settings = schema.settings
        {
          'tags' => [settings.fetch('tag')],
          'summary' => settings.dig('summaries', action) || "#{SUMMARY.fetch(action)} #{schema.type.tr('_', ' ')}",
          'description' => settings.dig('descriptions', action),
          'operationId' => "#{action}_#{schema.name}",
          'security' => security(action),
          'parameters' => parameters(action, path),
          'requestBody' => request_body(action),
          'responses' => responses(action)
        }.compact
      end

      private

      def writable(attributes)
        attributes - TIMESTAMPS - Array(schema.settings['read_only'])
      end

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
                 'relationships' => request_relationships(with_id ? :update : :create) }
        data['id'] = { 'type' => 'string' } if with_id
        object({ 'data' => object(data, with_id ? %w[type id] : %w[type]) }, %w[data])
      end

      def ref(name)
        { '$ref' => "#/components/schemas/#{name}" }
      end

      def security(action)
        signed_in = [{ 'bearer_auth' => [] }, { 'oauth2' => scopes(action) }]
        # A public operation still uses a credential when one is sent.
        Array(schema.settings['public']).include?(action) ? [{}, *signed_in] : signed_in
      end

      def scopes(action)
        controller = "better_together/api/v1/#{schema.name}_controller".camelize.constantize
        controller.required_scopes_for_action(action).map(&:to_s).sort
      end

      def responses(action)
        statuses = { SUCCESS.fetch(action) => success(action) }
        error_statuses(action).each { |code, name| statuses[code] = { '$ref' => "#/components/responses/#{name}" } }
        statuses['503'] = rate_limit_refusal if Array(schema.settings['rate_limited']).include?(action)
        statuses.sort.to_h
      end

      # Every status a client can expect; anything else fails the response check.
      def error_statuses(action)
        errors = { '400' => 'BadRequest', '403' => 'Forbidden' }
        errors['401'] = 'Unauthorized' unless Array(schema.settings['public']).include?(action)
        errors['404'] = 'NotFound' unless action == 'index'
        errors['422'] = 'Invalid' if %w[create update].include?(action)
        errors
      end

      def success_data(action, resource)
        case action
        when 'index' then { 'type' => 'array', 'items' => resource }
        when 'create'
          # A new record the caller may not read is reported as null.
          { 'anyOf' => [resource, { 'type' => 'null' }] }
        else resource
        end
      end

      def success(action)
        return { 'description' => 'Deleted' } if action == 'destroy'

        resource = ref("#{component_name}Resource")
        data = success_data(action, resource)
        body = { 'data' => data, 'included' => { 'type' => 'array' }, 'links' => { 'type' => 'object' },
                 'meta' => { 'type' => 'object' } }
        { 'description' => 'Success', 'content' => { JSONAPI_TYPE => { 'schema' => object(body, %w[data]) } } }
      end
    end
  end
end
