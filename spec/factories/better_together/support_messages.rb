# frozen_string_literal: true

FactoryBot.define do
  factory :better_together_support_message, class: 'BetterTogether::SupportMessage' do
    support_request { association :better_together_support_request }
    author { support_request.requester }
    body { 'It stops half way through.' }
    kind { 'reply' }
    source { 'web' }
  end
end
