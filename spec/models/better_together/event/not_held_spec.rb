# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Event do # rubocop:disable RSpec/SpecFilePathFormat
  subject(:event) { create(:better_together_event, status: 'not_held') }

  it 'has a not held status of its own that counts as off' do
    expect(event.reload).to be_status_not_held
    expect(event).to be_off
    expect(event).not_to be_status_cancelled
  end

  it 'leaves confirmed events on' do
    event.status = 'confirmed'

    expect(event).not_to be_off
  end

  it 'has a label in every locale' do
    %i[en es fr uk].each do |locale|
      expect(I18n.exists?('better_together.events.statuses.not_held', locale)).to be(true), "missing #{locale}"
    end
  end
end
