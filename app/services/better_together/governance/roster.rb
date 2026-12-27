# frozen_string_literal: true

module BetterTogether
  module Governance
    # The read path for who holds which seat or office on a governing body, now or on a past date. A membership
    # counts only when it has a mandate, so ordinary community members never appear. Viewer privacy is the
    # caller's job; pass listed_only for anything public.
    module Roster
      PRELOAD = [:governance_mandate, { role: :string_translations },
                 { member: [:string_translations, { profile_image_attachment: :blob }] }].freeze

      module_function

      def current(community, listed_only: false)
        holdings(community, listed_only:).current
      end

      # A date means the close of that day, so a handover day lists only the incoming holder. A term with no
      # known start is not claimed for any day before today.
      def held_on(community, date, listed_only: false)
        time = date.instance_of?(Date) ? date.in_time_zone.end_of_day : date
        scope = holdings(community, listed_only:).held_on(time)
        time < Time.current.beginning_of_day ? scope.where.not(starts_at: nil) : scope
      end

      def former(community, listed_only: false)
        holdings(community, listed_only:).former
      end

      # Every recorded term of one person on the body, latest first.
      def history(community, person, listed_only: false)
        latest_first = BetterTogether::PersonCommunityMembership.arel_table[:starts_at].desc.nulls_last

        holdings(community, listed_only:).recorded.where(member_id: person.id).reorder(latest_first)
      end

      # Every recorded seat and office one person has held, on any body, latest first.
      def served_by(person)
        BetterTogether::PersonCommunityMembership
          .recorded.where(member_id: person.id, id: BetterTogether::GovernanceMandate.select(:membership_id))
          .preload(:governance_mandate, { role: :string_translations }, { joinable: :string_translations })
          .order(BetterTogether::PersonCommunityMembership.arel_table[:starts_at].desc.nulls_last, :created_at)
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
