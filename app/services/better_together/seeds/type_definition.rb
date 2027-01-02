# frozen_string_literal: true

# rubocop:disable Metrics/AbcSize, Metrics/ClassLength, Metrics/MethodLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Layout/LineLength

module BetterTogether
  module Seeds
    # Declarative description of one seedable record type: which model it maps to, how a
    # record is found again (natural key), what a packet may write, and what it points at.
    # Built through the Registry DSL, frozen once registered.
    class TypeDefinition
      HOOKS = %i[before_resolve transform before_save after_plant export_scope].freeze
      Reference = Data.define(:name, :types, :optional, :many) do
        def initialize(name:, types:, optional:, many: false) = super
      end
      Attachment = Data.define(:name, :many)

      attr_reader :name, :model_name, :natural_key_columns, :natural_key_via_attribute, :within, :by_refs, :matching_attributes, :platform_column,
                  :writable_attributes, :translated_attributes, :references, :attachments,
                  :position_column, :depends_on, :hooks, :sti_column, :sti_allowed, :sti_profile, :viewer_scoped

      def initialize(name)
        @name = name.to_sym
        @natural_key_columns = [:identifier]
        @natural_key_via_attribute = false
        @within = nil
        @by_refs = []
        @matching_attributes = []
        @platform_column = :platform_id
        @writable_attributes = []
        @translated_attributes = []
        @references = {}
        @attachments = {}
        @depends_on = []
        @hooks = {}
        @viewer_scoped = false
      end

      def model
        model_name.constantize
      end

      # Resolves the record a packet key stands for, scoped to the target platform.
      # `parent_refs` carries already-resolved records for `within:` and `by_refs:` types.
      # `attributes` supplies the match value for types whose natural key is an attribute (via_attribute),
      # because their value (a URL path) cannot be a protocol key.
      def find(platform:, key:, parent_refs: {}, attributes: nil)
        scope = platform_column && model.column_names.include?(platform_column.to_s) ? model.where(platform_column => platform.id) : model.all
        return find_by_refs(scope, parent_refs, attributes) if by_refs.any?

        scope = scope.where(within_column => parent_refs.fetch(within).id) if within
        # Subclasses may share a natural-key value (a category identifier is unique per type).
        scope = scope.where(sti_column => attributes['type']) if natural_key_via_attribute && sti_column && attributes&.dig('type')
        column = natural_key_columns.first.to_s
        # An attribute with the key's own name overrides the key when written, so it is also what is stored.
        value = natural_key_via_attribute ? attributes&.dig(column) : (attributes&.dig(column) || key)
        value.nil? ? nil : scope.find_by(natural_key_columns.first => match_value(value))
      end

      def writable?(attribute)
        (writable_attributes + translated_attributes).include?(attribute.to_sym)
      end

      # What a record of the given subclass may carry: the type's own declarations plus whatever the
      # `sti_profile` derives from that subclass (its translated fields, attachments and references).
      # An unknown or missing subclass gets the base declarations only.
      def writable_attributes_for(type)
        writable_attributes + profile_for(type).fetch(:attributes, [])
      end

      def translated_attributes_for(type)
        (translated_attributes + profile_for(type).fetch(:translated, [])).uniq
      end

      def attachments_for(type)
        profile_for(type).fetch(:attachments, []).to_h { |name| [name.to_sym, Attachment.new(name.to_sym, false)] }.merge(attachments)
      end

      def references_for(type)
        profile_for(type).fetch(:references, {}).to_h do |slot, spec|
          [slot.to_sym, Reference.new(name: slot.to_sym, types: Array(spec[:to]).map(&:to_sym), optional: spec.fetch(:optional, true),
                                      many: spec.fetch(:many, false))]
        end.merge(references)
      end

      def profile_for(type)
        return {} unless sti_profile && type.present? && sti_allowed&.call&.include?(type.to_s)

        sti_profile.call(type.to_s.constantize)
      end

      def hook(name)
        hooks[name]
      end

      # Types that must be planted before this one: declared references plus explicit extras.
      def dependencies
        (references.values.flat_map(&:types) + depends_on).uniq - [name]
      end

      def validate!
        raise ArgumentError, "seed type #{name} needs a model" if model_name.blank?
        raise ArgumentError, "seed type #{name} needs a natural key" if natural_key_columns.empty? && by_refs.empty?
        raise ArgumentError, "seed type #{name}: within #{within} is not a reference" if within && !references.key?(within)

        missing = by_refs - references.keys
        raise ArgumentError, "seed type #{name}: by_refs #{missing.join(', ')} are not references" if missing.any?

        self
      end

      def freeze
        [writable_attributes, translated_attributes, references, attachments, depends_on, hooks, matching_attributes].each(&:freeze)
        super
      end

      # Whether a lookup needs this parent: a required one, or one the entry says it has.
      def requires_parent?(slot, entry)
        !references.fetch(slot).optional || entry.refs.key?(slot.to_s)
      end

      # The form a natural-key value takes once the model has stored it.
      def stored_key(value)
        stored_form(natural_key_columns.first, value)
      end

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

      # Collects the DSL calls; kept separate so a definition is read-only after registration.
      class Builder
        def initialize(definition)
          @definition = definition
        end

        def model(class_name)
          @definition.instance_variable_set(:@model_name, class_name)
        end

        def natural_key(*columns, within: nil, by_refs: [], matching: [], via_attribute: false)
          @definition.instance_variable_set(:@natural_key_columns, columns)
          @definition.instance_variable_set(:@natural_key_via_attribute, via_attribute)
          @definition.instance_variable_set(:@within, within)
          @definition.instance_variable_set(:@by_refs, Array(by_refs))
          # Plain columns that, with the referenced records, tell two join rows apart (an authorship's role).
          @definition.instance_variable_set(:@matching_attributes, Array(matching))
        end

        def platform_column(column)
          @definition.instance_variable_set(:@platform_column, column)
        end

        def attributes(*names)
          @definition.writable_attributes.concat(names)
        end

        # Opt in to packets setting `protected` (undeletable records). Off for every type unless declared.
        def protectable
          @definition.writable_attributes << :protected
        end

        def translated(*names)
          @definition.translated_attributes.concat(names)
        end

        def reference(name, to:, optional: false, many: false)
          @definition.references[name.to_sym] = Reference.new(name: name.to_sym, types: Array(to).map(&:to_sym), optional:, many:)
        end

        def attachment(name, many: false)
          @definition.attachments[name.to_sym] = Attachment.new(name.to_sym, many)
        end

        # Records members can see only some of. An export made for a viewer carries just what their policy
        # scope returns; the operator's full export ignores this.
        # A block replaces the policy scope with its own rule: |rows, viewer, platform|.
        def viewer_scoped(&rule)
          @definition.instance_variable_set(:@viewer_scoped, rule || true)
        end

        def position(column)
          @definition.instance_variable_set(:@position_column, column)
        end

        def depends_on(*types)
          @definition.depends_on.concat(types.map(&:to_sym))
        end

        # Single-table-inheritance column a record may choose its subclass through.
        def sti(column, allowed:, profile: nil)
          @definition.instance_variable_set(:@sti_column, column)
          @definition.instance_variable_set(:@sti_allowed, allowed)
          @definition.instance_variable_set(:@sti_profile, profile)
        end

        TypeDefinition::HOOKS.each do |hook_name|
          define_method(hook_name) { |&block| @definition.hooks[hook_name] = block }
        end
      end
    end
  end
end
# rubocop:enable Metrics/AbcSize, Metrics/ClassLength, Metrics/MethodLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Layout/LineLength
