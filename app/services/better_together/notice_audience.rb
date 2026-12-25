# frozen_string_literal: true

module BetterTogether
  # The people a platform or community notice may reach: current members who have a confirmed account.
  # Pending, suspended, ended and unclaimed people, and members of other platforms, are not included.
  class NoticeAudience
    def self.for(joinable)
      new(joinable).people
    end

    def initialize(joinable)
      @joinable = joinable
    end

    def people
      BetterTogether::Person.where(id: memberships.current.select(:member_id))
                            .where(id: confirmed_person_ids)
    end

    private

    attr_reader :joinable

    def memberships
      case joinable
      when BetterTogether::Platform then joinable.person_platform_memberships
      when BetterTogether::Community then joinable.person_community_memberships
      else raise ArgumentError, "No notice audience for #{joinable.class.name}"
      end
    end

    def confirmed_person_ids
      BetterTogether::Identification
        .where(identity_type: 'BetterTogether::Person', agent_type: 'BetterTogether::User', active: true,
               agent_id: BetterTogether.user_class.where.not(confirmed_at: nil).select(:id))
        .select(:identity_id)
    end
  end
end
