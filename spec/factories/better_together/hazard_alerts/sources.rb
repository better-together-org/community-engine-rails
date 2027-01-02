# frozen_string_literal: true

FactoryBot.define do
  factory :hazard_alerts_source, class: '::BetterTogether::HazardAlerts::Source' do
    sequence(:identifier) { |n| "alert-source-#{n}" }
    provider_key { 'fake' }
    config { {} }
    enabled { true }
  end

  factory :hazard_alerts_alert, class: '::BetterTogether::HazardAlerts::Alert' do
    association :source, factory: :hazard_alerts_source
    sequence(:external_key) { |n| "area-#{n}:SPW" }
    category { 'Met' }
    default_language { 'en' }
    texts { { 'en' => { 'title' => 'Snowfall warning', 'type_label' => 'Warning' } } }
  end

  factory :hazard_alerts_coverage, class: '::BetterTogether::HazardAlerts::Coverage' do
    association :source, factory: :hazard_alerts_source
    association :settlement, factory: :geography_settlement
    area_codes { [] }
  end
end
