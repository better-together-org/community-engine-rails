# frozen_string_literal: true

FactoryBot.define do
  factory :geography_settlement_identifier, class: 'BetterTogether::Geography::SettlementIdentifier' do
    association :settlement, factory: :geography_settlement
    scheme { 'wikidata' }
    sequence(:value) { |n| "Q#{n}" }
  end
end
