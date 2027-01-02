# frozen_string_literal: true

module BetterTogether
  # Who a broadcast reaches: everyone in its platform or community, narrowed to any communities and
  # people the sender picked. Picks never widen the audience beyond the platform or community.
  class BroadcastAudience
    def initialize(broadcast)
      @broadcast = broadcast
    end

    def people
      community_ids = broadcast.audience_ids(:community_ids)
      person_ids = broadcast.audience_ids(:person_ids)
      return base if community_ids.empty? && person_ids.empty?

      base.where(id: members_of(community_ids)).or(base.where(id: person_ids))
    end

    private

    attr_reader :broadcast

    def base
      NoticeAudience.for(broadcast.community || broadcast.platform)
    end

    def members_of(community_ids)
      BetterTogether::PersonCommunityMembership.current
                                               .where(joinable_id: broadcast.platform_communities.where(id: community_ids))
                                               .select(:member_id)
    end
  end
end
