# frozen_string_literal: true

module BetterTogether
  class PersonCommunityMembershipPolicy < PlatformRecordPolicy # rubocop:todo Style/Documentation
    def index?
      user.present? && can_manage_any_community_members?
    end

    def show?
      user.present? && (me? || can_manage_community_members?)
    end

    def create?
      user.present? && ((can_manage_community_members? && may_grant_role?) || self_service_membership_create?) && !background_joinable?
    end

    def edit?
      user.present? && can_manage_community_members? && !background_joinable?
    end

    def destroy?
      return false unless user.present?
      return leave_allowed? if me?

      can_manage_community_members? && !record.member.permitted_to?('manage_community_roles', record.joinable)
    end

    # Why removing one's own membership is refused, or nil. Controllers show it to the member.
    def destroy_denial_reason
      :last_organizer if user.present? && me? && sole_organizer?
    end

    def end?
      user.present? && !me? && can_manage_community_members?
    end

    def suspend?
      end?
    end

    def reinstate?
      user.present? && !me? && can_manage_community_members? && may_grant_role? && !record.current? && !background_joinable?
    end

    def leave?
      user.present? && me? && record.current?
    end

    class Scope < PlatformRecordPolicy::Scope # rubocop:todo Style/Documentation
      def resolve
        return scope.none unless user.present?

        platform_scoped(own_memberships.or(manageable_memberships).distinct)
      end

      private

      def own_memberships
        scope.where(member_id: agent.id)
      end

      def manageable_memberships
        scope.where(joinable_id: manageable_community_ids)
      end

      def manageable_community_ids
        BetterTogether::PersonCommunityMembership
          .joins(role: { role_resource_permissions: :resource_permission })
          .where(member_id: agent.id)
          .active
          .where(better_together_resource_permissions: { identifier: %w[manage_community_members manage_community_roles] })
          .select(:joinable_id)
      end
    end

    protected

    def me?
      record.respond_to?(:member) && record.member == agent
    end

    # Granting access to a background community is not offered; removing access stays possible.
    def background_joinable?
      record.try(:joinable).try(:background?) || false
    end

    def can_manage_community_members?
      community = record.try(:joinable)
      return false unless community

      permitted_to?('manage_community_members', community) ||
        permitted_to?('manage_community_roles', community)
    end

    # Handing someone the keeping of a board's records takes the right to manage roles, not only members.
    def may_grant_role?
      return true unless record.try(:role)&.identifier == BetterTogether::GoverningBody::RECORDS_KEEPER_ROLE

      permitted_to?('manage_community_roles', record.joinable)
    end

    def self_service_membership_create?
      return false unless me?
      return false unless record.joinable.respond_to?(:supports_self_service_membership?)

      joinable = record.joinable
      return false unless joinable.supports_self_service_membership? &&
                          (joinable.allows_direct_join? || joinable.membership_requests_enabled?)

      record.persisted? || self_service_terms?(joinable)
    end

    # Joining yourself grants the default role, no further than the community's self-service status,
    # and never while suspended there.
    def self_service_terms?(joinable)
      record.role == joinable.default_member_role &&
        [joinable.self_service_membership_status, 'pending'].include?(record.status) &&
        !BetterTogether::PersonCommunityMembership.exists?(member: agent, joinable:, status: 'suspended')
    end

    # A member may leave, except the only organizer, who would leave the community unmanaged.
    def leave_allowed?
      !sole_organizer?
    end

    def sole_organizer?
      return false unless record.role&.identifier == 'community_organizer'

      !BetterTogether::PersonCommunityMembership
        .current
        .joins(:role)
        .where(joinable_id: record.joinable_id, better_together_roles: { identifier: 'community_organizer' })
        .where.not(id: record.id).exists?
    end

    def can_manage_any_community_members?
      return false unless agent

      BetterTogether::PersonCommunityMembership
        .joins(role: { role_resource_permissions: :resource_permission })
        .where(member_id: agent.id)
        .where(better_together_resource_permissions: { identifier: %w[manage_community_members manage_community_roles] })
        .exists?
    end
  end
end
