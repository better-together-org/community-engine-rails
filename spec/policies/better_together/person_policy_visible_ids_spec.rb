# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::PersonPolicy, '.visible_ids' do
  let(:viewer) { create(:better_together_user, :confirmed) }
  let(:people) do
    [create(:better_together_person, privacy: 'public'), create(:better_together_person, privacy: 'private'),
     viewer.person]
  end

  it 'agrees with show? for each person', :aggregate_failures do
    [viewer, nil].each do |user|
      shown = people.select { |person| described_class.new(user, person).show? }.map(&:id)

      expect(described_class.visible_ids(user, people)).to eq(shown.to_set)
    end
  end
end
