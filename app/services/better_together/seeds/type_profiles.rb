# frozen_string_literal: true

module BetterTogether
  module Seeds
    # What a type definition allows for one subclass of its model.
    module TypeProfiles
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
        extra = profile_for(type).fetch(:attachments, [])
        extra.to_h { |name| [name.to_sym, TypeDefinition::Attachment.new(name.to_sym, false)] }.merge(attachments)
      end

      def references_for(type)
        slots = profile_for(type).fetch(:references, {})
        slots.to_h { |slot, spec| [slot.to_sym, profile_reference(slot, spec)] }.merge(references)
      end

      def profile_reference(slot, spec)
        TypeDefinition::Reference.new(name: slot.to_sym, types: Array(spec[:to]).map(&:to_sym),
                                      optional: spec.fetch(:optional, true), many: spec.fetch(:many, false))
      end

      def profile_for(type)
        return {} unless sti_profile && type.present? && sti_allowed&.call&.include?(type.to_s)

        sti_profile.call(type.to_s.constantize)
      end
    end
  end
end
