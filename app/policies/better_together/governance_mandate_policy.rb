# frozen_string_literal: true

module BetterTogether
  # Board records. Managed by the body's records keeper, or by a platform steward for a public body. A listed
  # mandate is readable by whoever may see the body; everyone else's stays with the holder and the keepers.
  class GovernanceMandatePolicy < PlatformRecordPolicy
    PERMISSION = 'manage_governance'

    def index? = true

    def show?
      own_record? || manages_governance? || (record.listed? && recorded? && body_visible?)
    end

    def create? = manages_governance?
    def update? = manages_governance?
    def destroy? = manages_governance?

    class Scope < Scope # rubocop:todo Style/Documentation
      def resolve
        visible = platform_scoped.where(listed: true, membership_id: memberships_in(visible_bodies).recorded)
        return visible unless agent

        visible.or(platform_scoped.where(membership_id: own_memberships))
               .or(platform_scoped.where(membership_id: memberships_in(managed_bodies)))
      end

      private

      def memberships_in(bodies)
        BetterTogether::PersonCommunityMembership.where(joinable_id: bodies).select(:id)
      end

      def own_memberships
        BetterTogether::PersonCommunityMembership.where(member_id: agent.id).select(:id)
      end

      def visible_bodies
        BetterTogether::CommunityPolicy::Scope.new(user, BetterTogether::Community).resolve.reselect(:id)
      end

      def managed_bodies
        ids = agent.person_community_memberships.current.includes(:joinable).map(&:joinable).uniq
                   .select { |body| agent.permitted_to?(PERMISSION, body) }.map(&:id)
        return ids unless platform_manager?

        BetterTogether::Community.where(id: ids)
                                 .or(BetterTogether::Community.where(privacy: 'public').within_privacy_ceiling)
                                 .select(:id)
      end
    end

    private

    def body
      record.membership&.joinable
    end

    def own_record?
      agent.present? && record.membership&.member_id == agent.id
    end

    def body_visible?
      body.present? && BetterTogether::CommunityPolicy.new(user, body).show?
    end

    def recorded?
      BetterTogether::PersonCommunityMembership.recorded.exists?(id: record.membership_id)
    end

    def manages_governance?
      return false unless agent.present? && body.present?
      return false unless body.platform_id == current_platform&.id

      permitted_to?(PERMISSION, body) || (platform_manager? && privacy_public?(body))
    end
  end
end
