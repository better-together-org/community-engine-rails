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

    # An extra platform role, or a current membership in one of the platform's communities or the
    # baseline platform membership. Where joining needs approval, only the primary community admits.
    def people
      relation = person_ids(admitting_memberships).or(person_ids(extra_role_memberships))
      relation = relation.or(person_ids(baseline_memberships)) unless approval_gated?

      relation.where.not(id: barred.select(:id))
    end

    # Not members whatever else they hold: suspended or removed from the platform, suspended from its
    # community, not yet confirmed (sign-up creates the community row first), or waiting to join.
    def barred
      suspended_platform = all_platform_memberships.where(status: 'suspended', role_id: baseline_role_ids)
      unconfirmed = all_platform_memberships.where(status: 'pending', role_id: baseline_role_ids)

      person_ids(suspended_platform).or(person_ids(unconfirmed)).or(removed_from_platform)
                                    .or(suspended_from_community).or(awaiting_approval)
    end

    private

    def person_ids(memberships)
      BetterTogether::Person.where(id: memberships.select(:member_id))
    end

    # The baseline row has ended or run out, and no other current platform role replaces it.
    def removed_from_platform
      person_ids(all_platform_memberships.history.where(role_id: baseline_role_ids))
        .where.not(id: all_platform_memberships.current.select(:member_id))
    end

    def primary_community_memberships
      BetterTogether::PersonCommunityMembership.where(joinable_id: @platform.community_id)
    end

    # Another current role in that community keeps someone in.
    def suspended_from_community
      person_ids(primary_community_memberships.where(status: 'suspended'))
        .where.not(id: primary_community_memberships.current.select(:member_id))
    end

    # Pending rows are join requests only where joining needs approval.
    def awaiting_approval
      return BetterTogether::Person.none unless approval_gated?

      person_ids(primary_community_memberships.where(status: 'pending'))
        .where.not(id: primary_community_memberships.current.select(:member_id))
        .where.not(id: extra_role_memberships.select(:member_id))
    end

    def admitting_memberships
      approval_gated? ? primary_community_memberships.current : community_memberships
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
