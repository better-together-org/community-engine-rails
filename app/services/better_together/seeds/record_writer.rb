# frozen_string_literal: true

# rubocop:disable Metrics/AbcSize, Metrics/MethodLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/ParameterLists, Naming/PredicateMethod, Layout/LineLength

module BetterTogether
  module Seeds
    # Writes a packet entry onto a record. Only registry-declared fields are ever assigned.
    module RecordWriter
      module_function

      def build(definition, entry, platform)
        klass = definition.model
        chosen = entry.attributes['type']
        if definition.sti_column && chosen
          raise ArgumentError, "#{chosen} is not an allowed #{definition.name} type" unless definition.sti_allowed.call.include?(chosen)

          klass = chosen.constantize
        end
        record = klass.new
        record.platform = platform if definition.platform_column && record.respond_to?(:platform=)
        if definition.by_refs.empty? && !definition.natural_key_via_attribute
          record.public_send("#{definition.natural_key_columns.first}=", entry.key)
        end
        record
      end

      def assign_fields(record, definition, entry)
        entry.attributes.except(definition.sti_column.to_s).each do |name, value|
          next if Sentinel.now?(value) && record.persisted?

          record.public_send("#{name}=", Sentinel.resolve(value))
        end
        entry.translations.each do |locale, fields|
          Mobility.with_locale(locale) { fields.each { |name, value| record.public_send("#{name}=", value) } }
        end
        assign_position(record, definition, entry.position)
        record
      end

      # An install seeded from an older packet may already use the listed position. The record then keeps the
      # position it has, or a new one takes the next free one, so upgrades never collide on the unique index.
      def assign_position(record, definition, position)
        column = definition.position_column
        return if column.nil? || position.nil? || position_taken?(record, column, position)

        record.public_send("#{column}=", position)
      end

      def position_taken?(record, column, position)
        # position_scope is private on some models.
        scope_columns = record.respond_to?(:position_scope, true) ? Array(record.send(:position_scope)) : []
        return false if scope_columns.empty?

        conditions = scope_columns.index_with { |name| record[name] }.merge(column => position)
        record.class.unscoped.where(conditions).where.not(id: record.id).exists?
      end

      def assign_refs(record, entry, targets)
        entry.refs.each_key { |slot| record.public_send("#{slot}=", targets.fetch(slot)) }
      end
    end
  end
end
# rubocop:enable Metrics/AbcSize, Metrics/MethodLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/ParameterLists, Naming/PredicateMethod, Layout/LineLength
