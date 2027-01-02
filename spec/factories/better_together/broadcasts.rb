# frozen_string_literal: true

FactoryBot.define do
  factory :better_together_broadcast, class: 'BetterTogether::Broadcast' do
    sequence(:subject) { |n| "Broadcast subject #{n}" }
    sequence(:body) { |n| "Broadcast body #{n}" }
    kind { community ? 'community_announcement' : 'platform_update' }
    platform { BetterTogether::Platform.find_by(host: true) || association(:better_together_platform, :host) }
    sender factory: :better_together_person
  end
end
