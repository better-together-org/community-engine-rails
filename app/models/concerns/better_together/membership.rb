# frozen_string_literal: true

module BetterTogether
  # Concern that when included allows model to be joined via memberships
  module Membership
    extend ActiveSupport::Concern

    included do
      def self.membership(member_class:, joinable_class:)
        belongs_to :joinable,
                   class_name: joinable_class,
                   autosave: true
        belongs_to :member,
                   class_name: member_class,
                   touch: true
        belongs_to :role, -> { where(resource_type: BetterTogether::Membership.role_resource_types(joinable_class)) }

        validates :member, :role, :joinable, presence: true
        validate :role_not_already_held
        validate :role_belongs_to_joinable_platform
        validate :role_fits_joinable
      end

      def self.extra_permitted_attributes
        super + %i[member_id joinable_id role_id]
      end
    end

    # The joinable class plus any registered subtypes of it (CommunitySubtype), whose roles it can hold.
    def self.role_resource_types(joinable_class)
      base = joinable_class.constantize
      subtypes = Resourceful.allowed_resource_classes.select { |name| name.safe_constantize&.then { |klass| klass < base } }

      [joinable_class, *subtypes]
    end

    private

    # A subtype's own roles belong to that subtype: an ordinary community, or another subtype, cannot hold them.
    def role_fits_joinable
      return if role.blank? || joinable.blank? || !subtype_role?

      errors.add(:role, :invalid) unless joinable.class.ancestors.map(&:name).include?(role.resource_type)
    end

    def subtype_role?
      base = self.class.reflect_on_association(:joinable).klass

      BetterTogether::Membership.role_resource_types(base.name).drop(1).include?(role.resource_type)
    end

    # A role can be held again in a later term, but not twice over the same period. Ended rows are history.
    def role_not_already_held
      return if member_id.blank? || joinable_id.blank? || role_id.blank? || self[:status] == 'ended'

      errors.add(:role_id, :taken) if overlapping_terms(other_holdings).exists?
    end

    def other_holdings
      self.class.where(member_id:, joinable_id:, role_id:).where.not(id:).where.not(status: 'ended')
    end

    def overlapping_terms(scope)
      return scope unless has_attribute?(:starts_at)

      scope = scope.where(term_bound(:starts_at, :lt, ends_at)) if ends_at
      scope = scope.where(term_bound(:ends_at, :gt, starts_at)) if starts_at
      scope
    end

    # An open bound on the other term overlaps anything on that side.
    def term_bound(column, comparison, time)
      attribute = self.class.arel_table[column]
      attribute.eq(nil).or(attribute.public_send(comparison, time))
    end

    # Roles are per platform, so a membership can only hold a role defined on its own platform.
    def role_belongs_to_joinable_platform
      return if role.blank? || joinable.blank? || role.platform_id.blank?

      owner_id = joinable_platform_id
      errors.add(:role, :invalid) if owner_id.present? && owner_id != role.platform_id
    end

    def joinable_platform_id
      joinable.is_a?(BetterTogether::Platform) ? joinable.id : joinable.try(:platform_id)
    end
  end
end
