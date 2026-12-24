# frozen_string_literal: true

FactoryBot.define do
  factory :better_together_monitoring_rule, class: 'BetterTogether::MonitoringRule' do
    platform { BetterTogether::Platform.find_by(host: true) || association(:better_together_platform) }
    kind { 'term' }
    sequence(:value) { |n| "watchword#{n}" }
    category { 'spam_or_scam' }
    severity { 'low' }
    active { true }
  end
end
