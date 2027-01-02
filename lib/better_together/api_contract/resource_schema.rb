# frozen_string_literal: true

module BetterTogether
  module ApiContract
    # Schemas for one JSON:API resource, read from the resource class and its model's columns.
    class ResourceSchema
      COLUMN_TYPES = {
        string: { 'type' => 'string' }, text: { 'type' => 'string' }, uuid: { 'type' => 'string', 'format' => 'uuid' },
        integer: { 'type' => 'integer' }, float: { 'type' => 'number' }, decimal: { 'type' => 'number' },
        boolean: { 'type' => 'boolean' }, datetime: { 'type' => 'string', 'format' => 'date-time' },
        date: { 'type' => 'string', 'format' => 'date' }, json: { 'type' => 'object' }, jsonb: { 'type' => 'object' }
      }.freeze

      attr_reader :name, :resource, :settings

      def initialize(name, settings)
        @name = name
        @settings = settings
        @resource = JSONAPI::Resource.resource_klass_for("better_together/api/v1/#{name}")
      end

      def type
        resource._type.to_s
      end

      def filters
        resource._allowed_filters.keys.map(&:to_s).sort - ['id']
      end

      def relationships
        resource._relationships.to_h { |key, value| [key.to_s, value.is_a?(JSONAPI::Relationship::ToMany)] }
      end

      # Every attribute a response can carry. Fields hidden from an anonymous viewer must be declared as
      # write_only (never returned) or restricted (returned to some viewers), so a new one cannot slip by.
      def readable_attributes
        hidden = attribute_names - anonymous_fields
        undeclared = hidden - write_only - restricted.keys
        raise Error, "#{name}: declare #{undeclared.join(', ')} as write_only or restricted" if undeclared.any?

        attribute_names - write_only
      end

      def creatable_attributes
        resource.creatable_fields({}).map(&:to_s) & attribute_names
      end

      def updatable_attributes
        resource.updatable_fields({}).map(&:to_s) & attribute_names
      end

      # Relationships a request may set.
      def writable_relationships(action)
        fields = action == :update ? resource.updatable_fields({}) : resource.creatable_fields({})
        relationships.keys & fields.map(&:to_s)
      end

      def property(attribute, direction)
        schema = declared_type(attribute) || inferred_type(attribute)
        raise Error, "#{name}: give #{attribute} a type in config/api_contract/resources/#{name}.yml" unless schema

        note = restricted[attribute] if direction == :read
        note ? schema.merge('description' => note) : schema
      end

      private

      def attribute_names
        resource._attributes.keys.map(&:to_s) - ['id']
      end

      # What a visitor with no account is given for a record they may open. A blank record is in no
      # policy scope, so a resource that hides unreadable records names that check in `visibility_check`.
      def anonymous_fields
        probe = resource.new(model.new, current_user: nil)
        check = settings['visibility_check']
        probe.define_singleton_method(check) { true } if check
        probe.fetchable_fields.map(&:to_s)
      end

      def write_only
        Array(settings['write_only'])
      end

      def restricted
        settings.fetch('restricted', {})
      end

      def model
        resource._model_class
      end

      def declared_type(attribute)
        settings.dig('types', attribute)&.then { |type| type.is_a?(String) ? { 'type' => [type, 'null'] } : type }
      end

      def inferred_type(attribute)
        column = model.columns_hash[attribute]
        return column_type(column) if column && COLUMN_TYPES.key?(column.type)

        nullable(COLUMN_TYPES[:string], true) if translated?(attribute)
      end

      def column_type(column)
        type = COLUMN_TYPES.fetch(column.type)
        # PostgreSQL array columns serialize as lists of the element type.
        type = { 'type' => 'array', 'items' => type } if column.respond_to?(:array) && column.array
        nullable(type, column.null)
      end

      def translated?(attribute)
        return true if model.respond_to?(:mobility_attributes) && model.mobility_attributes.map(&:to_s).include?(attribute)

        model.reflect_on_association("rich_text_#{attribute}").present?
      end

      def nullable(schema, null)
        null ? schema.merge('type' => [schema['type'], 'null']) : schema
      end
    end
  end
end
