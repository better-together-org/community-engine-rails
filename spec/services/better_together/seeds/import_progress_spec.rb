# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Seeds::ImportProgress do
  let(:import) { create(:better_together_seed_import, status: 'planting') }
  let(:progress) { described_class.new(import) }

  before { allow(Turbo::StreamsChannel).to receive(:broadcast_update_to) }

  it 'sends the first and last counts and throttles those between' do
    1.upto(5) { |done| progress.call(done, 5) }

    expect(Turbo::StreamsChannel).to have_received(:broadcast_update_to).twice
  end

  it 'never fails an import when the cable is down' do
    allow(Turbo::StreamsChannel).to receive(:broadcast_update_to).and_raise(IOError, 'redis down')

    expect { progress.call(1, 2) }.not_to raise_error
  end
end
