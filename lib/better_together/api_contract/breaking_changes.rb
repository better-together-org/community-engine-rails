# frozen_string_literal: true

require_relative 'document_shapes'

module BetterTogether
  module ApiContract
    # What an existing client could rely on in the old document and no longer can in the new one. Each
    # operation is compared with its references expanded, so inline and shared schemas are treated alike.
    class BreakingChanges
      include DocumentShapes

      def initialize(old_document, new_document)
        @old = old_document
        @new = new_document
      end

      def list
        old = operations(@old)
        new = operations(@new)
        removed = (old.keys - new.keys).map { |key| "#{key}: operation removed" }
        removed + (old.keys & new.keys).flat_map { |key| compare(key, old[key], new[key]) }
      end

      private

      def operations(document)
        document.fetch('paths', {}).flat_map do |path, item|
          item.slice(*VERBS).map { |verb, operation| [ApiContract.key(verb, path), expand(document, operation)] }
        end.to_h
      end

      def expand(document, node, seen = [])
        case node
        when Array then node.map { |child| expand(document, child, seen) }
        when Hash then expand_hash(document, node, seen)
        else node
        end
      end

      def expand_hash(document, node, seen)
        ref = node['$ref']
        return node.transform_values { |child| expand(document, child, seen) } unless ref
        return {} if seen.include?(ref)

        expand(document, document.dig(*ref.delete_prefix('#/').split('/')) || {}, [*seen, ref])
      end

      def compare(key, old, new)
        [parameters(old, new), request(old, new), responses(old, new), security(old, new)]
          .flatten.map { |message| "#{key}: #{message}" }
      end

      def parameters(old, new)
        before = index_parameters(old)
        after = index_parameters(new)
        (before.keys - after.keys).map { |name| "parameter #{name} removed" } +
          after.select { |name, value| value['required'] && !before.dig(name, 'required') }
               .keys.map { |name| "parameter #{name} is now required" }
      end

      def index_parameters(operation)
        Array(operation['parameters']).to_h { |parameter| [parameter['name'], parameter] }
      end

      def request(old, new)
        before = body(old['requestBody'])
        after = body(new['requestBody'])
        return [] unless after

        lost = before ? names(before) - names(after) : []
        lost.map { |name| "request field #{name} removed" } + type_changes('request', before, after) +
          (required(after) - required(before || {})).map { |name| "request field #{name} is now required" }
      end

      def responses(old, new)
        old.fetch('responses', {}).select { |status, _| status.start_with?('2') }.flat_map do |status, response|
          replacement = new.dig('responses', status)
          next "response #{status} removed" unless replacement

          before = body(response) || {}
          after = body(replacement) || {}
          (names(before) - names(after)).map { |name| "response field #{name} removed" } +
            type_changes('response', before, after)
        end
      end

      def security(old, new)
        return ['authentication is now required'] if anonymous?(old) && !anonymous?(new)

        scopes(new) - scopes(old) == [] ? [] : ["scope #{(scopes(new) - scopes(old)).join(', ')} is now required"]
      end

      def scopes(operation)
        Array(operation['security']).flat_map { |requirement| requirement.values.flatten }.uniq
      end

      def body(container)
        content = container && container['content']
        content && content.values.first['schema']
      end

      def type_changes(label, before, after)
        return [] unless before

        new_types = types(after)
        types(before).filter_map do |name, type|
          "#{label} field #{name} changed type" if new_types.key?(name) && new_types[name] != type
        end
      end

      def names(schema)
        types(schema).keys
      end

      # Every property, as a dotted path, with its type. Array items share their parent's path.
      def types(schema, prefix = nil)
        schema = present_branch(schema)
        nested = schema['items'] ? types(schema['items'], prefix) : {}
        schema.fetch('properties', {}).each_with_object(nested) do |(name, child), found|
          path = [prefix, name].compact.join('.')
          found[path] = Array(child['type']).sort
          found.merge!(types(child, path))
        end
      end

      def required(schema, prefix = nil)
        schema = present_branch(schema)
        own = Array(schema['required']).map { |name| [prefix, name].compact.join('.') }
        own + schema.fetch('properties', {}).flat_map { |name, child| required(child, [prefix, name].compact.join('.')) }
      end
    end
  end
end
