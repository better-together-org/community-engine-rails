# frozen_string_literal: true

FactoryBot.define do
  factory :geography_place_version, class: 'BetterTogether::Geography::PlaceVersion' do
    association :place, factory: :geography_region
    name { 'Old name' }
    valid_from { Date.new(2000, 1, 1) }
    authority { 'Test authority' }
  end
end
