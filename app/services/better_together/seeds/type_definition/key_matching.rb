# frozen_string_literal: true

module BetterTogether
  module Seeds
    class TypeDefinition
      # How a packet's key value is matched against what the model has stored.
      module KeyMatching
        private

        # Some models normalize a key in its writer (identifier parameterizes, for example), so a lookup
        # must use the form the writer would store, or a rerun never finds what it planted.
        def stored_form(column, value)
          # A model that normalizes a key while validating, not in its writer, says so itself.
          return model.stored_natural_key(column, value) if model.respond_to?(:stored_natural_key)

          probe = model.new
          probe.public_send("#{column}=", value)
          probe.public_send(column)
        rescue StandardError
          value
        end

        # Packets carry times to the millisecond, so a time key matches anything stored within that millisecond.
        def match_value(value)
          stored = stored_form(natural_key_columns.first, value)
          return stored unless stored.respond_to?(:utc)

          from = stored.floor(3)
          from...(from + 0.001)
        end

        def within_column
          model.reflect_on_association(within).foreign_key
        end

        # rubocop:disable-next Metrics/AbcSize
        def find_by_refs(scope, parent_refs, attributes)
          conditions = by_refs.to_h { |ref| [model.reflect_on_association(ref).foreign_key, parent_id(parent_refs, ref)] }
          matching_attributes.each do |column|
            conditions[column.to_s] = attributes&.dig(column.to_s) || model.column_defaults[column.to_s]
          end
          scope.find_by(conditions)
        end

        # An optional parent that a record does not have is part of its key too.
        def parent_id(parent_refs, ref)
          references.fetch(ref).optional ? parent_refs[ref]&.id : parent_refs.fetch(ref).id
        end
      end
    end
  end
end
