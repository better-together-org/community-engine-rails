# frozen_string_literal: true

FactoryBot.define do
  factory :better_together_support_event, class: 'BetterTogether::SupportEvent' do
    support_request { association :better_together_support_request }
    actor { support_request.requester }
    action { 'created' }
  end
end
