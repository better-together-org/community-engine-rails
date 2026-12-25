# frozen_string_literal: true

module BetterTogether
  module ApiContract
    # What an existing client could rely on in the old document and no longer can in the new one.
    class BreakingChanges
      def initialize(old_document, new_document)
        @old = old_document
        @new = new_document
      end

      def list
        removed_operations + removed_properties + new_requirements
      end

      private

      def operations(document)
        document.fetch('paths', {}).flat_map do |path, item|
          item.slice(*VERBS).map { |verb, operation| [ApiContract.key(verb, path), operation] }
        end.to_h
      end

      def removed_operations
        (operations(@old).keys - operations(@new).keys).map { |key| "#{key}: operation removed" }
      end

      def removed_properties
        shared_schemas.flat_map do |name, old, new|
          (properties(old) - properties(new)).map { |property| "#{name}: #{property} removed" }
        end
      end

      def new_requirements
        shared_schemas.flat_map do |name, old, new|
          (required(new) - required(old)).map { |property| "#{name}: #{property} is now required" }
        end
      end

      def shared_schemas
        old = @old.dig('components', 'schemas') || {}
        new = @new.dig('components', 'schemas') || {}
        (old.keys & new.keys).map { |name| [name, old[name], new[name]] }
      end

      # Nested property names as dotted paths.
      def properties(schema, prefix = nil)
        schema.fetch('properties', {}).flat_map do |name, child|
          path = [prefix, name].compact.join('.')
          [path, *properties(child, path)]
        end
      end

      def required(schema, prefix = nil)
        own = Array(schema['required']).map { |name| [prefix, name].compact.join('.') }
        own + schema.fetch('properties', {}).flat_map { |name, child| required(child, [prefix, name].compact.join('.')) }
      end
    end
  end
end
