# frozen_string_literal: true

module BetterTogether
  # Who counts as a member of a platform, for audiences such as `community` profile privacy.
  class PlatformMembers
    def initialize(platform)
      @platform = platform
    end

    def include?(person)
      person.present? && people.exists?(id: person.id)
    end

    # A current membership in one of the platform's communities, an extra platform role, or, where
    # joining needs no approval, the baseline platform membership every account holds.
    def people
      relation = person_ids(community_memberships).or(person_ids(extra_role_memberships))
      relation = relation.or(person_ids(baseline_memberships)) unless approval_gated?

      relation.where.not(id: barred.select(:id))
    end

    # Suspended on the platform, or still waiting on (or suspended from) its community.
    def barred
      suspended = all_platform_memberships.where(status: 'suspended', role_id: baseline_role_ids)
      waiting = BetterTogether::PersonCommunityMembership.where(joinable_id: @platform.community_id,
                                                                status: %w[pending suspended])

      person_ids(suspended).or(person_ids(waiting).where.not(id: community_memberships.select(:member_id)))
    end

    private

    def person_ids(memberships)
      BetterTogether::Person.where(id: memberships.select(:member_id))
    end

    def community_memberships
      own = BetterTogether::Community.where(platform_id: @platform.id).or(
        BetterTogether::Community.where(id: @platform.community_id)
      )

      BetterTogether::PersonCommunityMembership.current.where(joinable_id: own.select(:id))
    end

    def all_platform_memberships
      BetterTogether::PersonPlatformMembership.where(joinable_id: @platform.id)
    end

    def baseline_memberships
      all_platform_memberships.current.where(role_id: baseline_role_ids)
    end

    def extra_role_memberships
      all_platform_memberships.current.where.not(role_id: baseline_role_ids)
    end

    def baseline_role_ids
      BetterTogether::Role.where(identifier: BaselinePlatformMembership::IDENTIFIER).select(:id)
    end

    def approval_gated?
      @platform.membership_requests_enabled_for?(@platform.community)
    end
  end
end
