# frozen_string_literal: true

# rubocop:disable Metrics/AbcSize, Metrics/MethodLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/ParameterLists, Naming/PredicateMethod, Layout/LineLength

module BetterTogether
  module Seeds
    # Flat, comparable view of the fields a packet entry owns on a record. Keys look like
    # "attr:slug", "tr:fr:title", "ref:parent" and "position". Used to tell an unedited
    # planted record from one a steward changed, and to decide whether a plant is a no-op.
    module Snapshot
      module_function

      def keys_for(entry)
        keys = entry.attributes.reject { |_, v| Sentinel.now?(v) }.keys.map { |a| "attr:#{a}" }
        entry.translations.each { |locale, fields| fields.each_key { |f| keys << "tr:#{locale}:#{f}" } }
        keys.concat(entry.refs.keys.map { |slot| "ref:#{slot}" })
        keys << 'position' unless entry.position.nil?
        keys
      end

      # Reads the named keys off a record.
      def read(record, definition, keys)
        keys.to_h { |key| [key, value_for(record, definition, key)] }
      end

      # What the entry will write, in the same normalised form as `read`.
      # `locate` finds the record behind a ref whose target is numbered within its own parent.
      def proposed(scratch, definition, entry, locate: nil)
        RecordWriter.assign_fields(scratch, definition, entry)
        values = read(scratch, definition, keys_for(entry).grep_v(/\Aref:/))
        entry.refs.each do |slot, ref|
          values["ref:#{slot}"] = ref.is_a?(Array) ? ref.map { |item| proposed_ref(item, locate) } : proposed_ref(ref, locate)
        end
        values
      end

      def proposed_ref(ref, locate = nil)
        definition = Registry.fetch(ref['type'])
        return "#{ref['type']}:#{locate&.call(ref)&.id}" if definition.keyed_within_parent?

        "#{ref['type']}:#{definition.stored_key(ref['key'])}"
      end

      # True when `current` holds everything `proposed` says. A hash-valued store (css_settings) is filled in
      # with defaults by the model, so a packet that names only some keys still matches the stored record.
      def covers?(current, proposed)
        return current == proposed unless proposed.is_a?(Hash) && current.is_a?(Hash)

        proposed.all? { |k, v| covers?(current[k], v) }
      end

      def fingerprint(flat)
        Digest::SHA256.hexdigest(JSON.generate(flat.sort.to_h))
      end

      def value_for(record, definition, key)
        kind, rest = key.split(':', 2)
        case kind
        when 'attr' then normalise(record.public_send(rest))
        when 'tr' then translation(record, rest)
        when 'ref' then reference_key(record, definition, rest)
        else normalise(record.public_send(definition.position_column || :position))
        end
      end

      def translation(record, rest)
        locale, field = rest.split(':', 2)
        Mobility.with_locale(locale) { normalise(record.public_send(field)) }
      end

      def reference_key(record, definition, slot)
        target = record.public_send(slot)
        return nil unless target

        ref = definition.references_for(record.class.name).fetch(slot.to_sym)
        return Array(target).map { |item| key_of(ref, item) } if ref.many

        key_of(ref, target)
      end

      def key_of(ref, target)
        type = ref.types.find { |t| target.is_a?(Registry.fetch(t).model) }
        return "#{target.class.name}:#{target.id}" unless type

        definition = Registry.fetch(type)
        "#{type}:#{definition.keyed_within_parent? ? target.id : target.public_send(definition.natural_key_columns.first)}"
      end

      def normalise(value)
        value = value.to_plain_text if value.respond_to?(:to_plain_text)
        value = value.utc.iso8601(3) if value.respond_to?(:utc) && value.respond_to?(:iso8601)
        value.is_a?(String) ? value.strip : value.as_json
      end
    end
  end
end
# rubocop:enable Metrics/AbcSize, Metrics/MethodLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/ParameterLists, Naming/PredicateMethod, Layout/LineLength
