# frozen_string_literal: true

FactoryBot.define do
  factory :better_together_governance_mandate, class: 'BetterTogether::GovernanceMandate',
                                               aliases: %i[governance_mandate] do
    membership factory: %i[better_together_person_community_membership]
    kind { 'elected' }
  end
end
