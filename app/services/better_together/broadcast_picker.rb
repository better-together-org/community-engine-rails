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

    # Saved picks that are no longer on offer (they left, or this sender cannot see them). The form keeps them
    # listed, so a save never drops them without the sender saying so.
    def unavailable_ids(key)
      offered = key.to_s == 'community_ids' ? communities : people
      broadcast.audience_ids(key) - ids_within(offered, broadcast.audience_ids(key))
    end

    # Narrows the broadcast to the requested audience. A pick the sender may not make marks the broadcast
    # invalid: dropping it silently could leave an empty list, which means everyone.
    def apply(requested)
      unless well_formed?(requested)
        broadcast.unreachable_picks = true
        return
      end

      narrow(requested.to_h.stringify_keys.transform_values { |ids| ids.compact_blank.uniq })
    end

    private

    attr_reader :broadcast, :user

    def narrow(requested)
      picked = {
        'community_ids' => ids_within(communities, requested['community_ids']),
        'person_ids' => ids_within(people, requested['person_ids'])
      }
      broadcast.unreachable_picks = beyond_reach?(requested, picked)
      # A refused request is shown back as it was made, so resubmitting cannot quietly widen it.
      broadcast.audience = broadcast.unreachable_picks ? requested : picked
    end

    def beyond_reach?(requested, picked)
      requested.any? { |key, ids| ids.size != picked[key].size }
    end

    def well_formed?(requested)
      requested.respond_to?(:to_h) &&
        requested.to_h.all? { |key, ids| BetterTogether::Broadcast::AUDIENCE_KEYS.include?(key.to_s) && ids.is_a?(Array) }
    end

    def ids_within(relation, ids)
      relation.where(id: Array(ids)).map(&:id)
    end

    def scoped(model)
      Pundit.policy_scope!(user, model)
    end
  end
end
