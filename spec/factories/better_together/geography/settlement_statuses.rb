# frozen_string_literal: true

FactoryBot.define do
  factory :geography_settlement_status, class: 'BetterTogether::Geography::SettlementStatus' do
    association :settlement, factory: :geography_settlement
    municipal_status { 'town' }
    authority { 'Test authority' }
  end
end
