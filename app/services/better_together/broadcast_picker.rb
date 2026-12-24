# frozen_string_literal: true

module BetterTogether
  # The communities and people a sender may narrow a broadcast to: those they can already see, inside
  # the broadcast's own platform or community.
  class BroadcastPicker
    def initialize(broadcast, user)
      @broadcast = broadcast
      @user = user
    end

    def communities
      return BetterTogether::Community.none if broadcast.community

      scoped(BetterTogether::Community).where(id: broadcast.platform_communities)
    end

    def people
      reachable = NoticeAudience.for(broadcast.community || broadcast.platform)
      scoped(BetterTogether::Person).where(id: reachable.select(:id))
    end

    private

    attr_reader :broadcast, :user

    def scoped(model)
      Pundit.policy_scope!(user, model)
    end
  end
end
