# frozen_string_literal: true

module BetterTogether
  module Governance
    # The read path for who holds which seat or office on a governing body, now or on a past date. A membership
    # counts only when it has a mandate, so ordinary community members never appear. Viewer privacy is the
    # caller's job; pass listed_only for anything public.
    module Roster
      PRELOAD = [:governance_mandate, :role, { member: [:string_translations] }].freeze

      module_function

      def current(community, listed_only: false)
        holdings(community, listed_only:).current
      end

      def held_on(community, date, listed_only: false)
        holdings(community, listed_only:).held_on(date.is_a?(Date) ? date.in_time_zone : date)
      end

      def former(community, listed_only: false)
        holdings(community, listed_only:).former
      end

      # Every recorded term of one person on the body, latest first.
      def history(community, person, listed_only: false)
        holdings(community, listed_only:).recorded.where(member_id: person.id).reorder(starts_at: :desc)
      end

      def holdings(community, listed_only: false)
        mandates = listed_only ? BetterTogether::GovernanceMandate.listed : BetterTogether::GovernanceMandate.all

        BetterTogether::PersonCommunityMembership
          .where(joinable_id: community.id, id: mandates.select(:membership_id))
          .preload(PRELOAD).order(:starts_at, :created_at)
      end
    end
  end
end
