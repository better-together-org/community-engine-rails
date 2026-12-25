# frozen_string_literal: true

FactoryBot.define do
  factory :better_together_support_request, class: 'BetterTogether::SupportRequest' do
    platform { BetterTogether::Platform.find_by(host: true) || association(:better_together_platform) }
    requester { association :better_together_person }
    category { 'technical' }
    subject { 'I cannot upload a file' }
    status { 'open' }
    source { 'web' }

    trait :unconfirmed do
      requester { nil }
      guest_name { 'Sam Visitor' }
      guest_email { 'sam.visitor@example.test' }
      status { 'unconfirmed' }
      source { 'public' }
    end
  end
end
