# frozen_string_literal: true

# spec/factories/person_community_memberships.rb

FactoryBot.define do
  factory :better_together_person_community_membership,
          class: 'BetterTogether::PersonCommunityMembership',
          aliases: %i[person_community_membership] do
    id { SecureRandom.uuid }
    association :joinable, factory: :better_together_community
    association :member, factory: :better_together_person
    association :role, factory: %i[better_together_role community_role] # the membership only reads community roles back
    status { 'active' } # Explicitly set active for tests
  end
end
