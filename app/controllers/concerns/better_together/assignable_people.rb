# frozen_string_literal: true

module BetterTogether
  # The people the current person may pick to invite or add: platform managers see the platform's
  # members, everyone else only the people the person policy lets them see.
  module AssignablePeople
    extend ActiveSupport::Concern

    included do
      helper_method :assignable_people_scope
    end

    private

    def assignable_people_scope
      return current_platform_people_scope if can_manage_platform_people?

      policy_scope(BetterTogether::Person)
    end

    def can_manage_platform_people?
      return false unless helpers.current_person

      %w[manage_platform manage_platform_members manage_platform_roles manage_platform_settings].any? do |permission|
        helpers.current_person.permitted_to?(permission)
      end
    end

    def current_platform_people_scope
      platform = Current.platform || BetterTogether::Platform.find_by(host: true)
      return BetterTogether::Person.none unless platform

      person_ids = BetterTogether::PersonPlatformMembership
                   .active
                   .where(joinable: platform)
                   .pluck(:member_id)

      if platform.host? && platform.community.present?
        person_ids |= BetterTogether::PersonCommunityMembership
                      .active
                      .where(joinable: platform.community)
                      .pluck(:member_id)
      end

      BetterTogether::Person.where(id: person_ids).includes(:string_translations)
    end
  end
end
