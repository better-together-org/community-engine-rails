# frozen_string_literal: true

module BetterTogether
  module ApiContract
    # The two reads JSON:API routes for a relationship: the linkage and the related records.
    class RelationshipOperations
      include ParameterList

      ACTIONS = %w[show_relationship show_related_resource index_related_resources].freeze

      def initialize(source_schema, target_types)
        @source = source_schema
        @target_types = target_types
      end

      def operation(route)
        name = route.relationship
        linkage = route.action == 'show_relationship'
        {
          'tags' => [@source.settings.fetch('tag')],
          'summary' => summary(name, linkage),
          'operationId' => "#{linkage ? 'linkage' : 'related'}_#{@source.name}_#{name}",
          'security' => [{ 'bearer_auth' => [] }, { 'oauth2' => scopes(route) }],
          'parameters' => route_parameters(route),
          'responses' => responses(linkage ? linkage_body(name) : related_body(name))
        }
      end

      private

      def summary(name, linkage)
        subject = "#{name.tr('_', ' ')} of one of the #{@source.type.tr('_', ' ')}"
        linkage ? "Get the identifiers for the #{subject}" : "Get the #{subject}"
      end

      def to_many?(name)
        @source.relationships.fetch(name)
      end

      def scopes(route)
        controller = "#{route.controller}_controller".camelize.constantize
        controller.required_scopes_for_action(route.action).map(&:to_s).sort
      end

      def route_parameters(route)
        list = route.path.scan(/\{(\w+)\}/).flatten.map { |name| parameter(name, 'path', { 'type' => 'string' }, true) }
        return list unless route.action == 'index_related_resources'

        list + [parameter('page[number]', 'query', { 'type' => 'integer', 'minimum' => 1 }),
                parameter('page[size]', 'query', { 'type' => 'integer', 'minimum' => 1, 'maximum' => 100 })]
      end

      def responses(body)
        errors = { '400' => 'BadRequest', '401' => 'Unauthorized', '403' => 'Forbidden' }
        success = { 'description' => 'Success', 'content' => { ResourceOperations::JSONAPI_TYPE => { 'schema' => body } } }
        refusals = errors.transform_values { |name| { '$ref' => "#/components/responses/#{name}" } }
        # These routes refuse a record with an empty, non-JSON body, so none is described.
        { '200' => success }.merge(refusals).merge('404' => { 'description' => 'Not found, or not visible to you' })
      end

      def linkage_body(name)
        identifier = object({ 'type' => { 'type' => 'string' }, 'id' => { 'type' => 'string' } }, %w[type id])
        data = to_many?(name) ? list(identifier) : optional(identifier)
        object({ 'data' => data, 'links' => { 'type' => 'object' } }, %w[links])
      end

      def related_body(name)
        type = @target_types[@source.resource._relationships[name.to_sym].type.to_s]
        record = type ? { '$ref' => "#/components/schemas/#{type}Resource" } : { 'type' => 'object' }
        object({ 'data' => to_many?(name) ? list(record) : optional(record), 'included' => { 'type' => 'array' },
                 'links' => { 'type' => 'object' }, 'meta' => { 'type' => 'object' } }, %w[data])
      end

      def list(items)
        { 'type' => 'array', 'items' => items }
      end

      def optional(definition)
        { 'anyOf' => [definition, { 'type' => 'null' }] }
      end

      def object(properties, required)
        { 'type' => 'object', 'additionalProperties' => false, 'properties' => properties, 'required' => required }
      end
    end
  end
end
