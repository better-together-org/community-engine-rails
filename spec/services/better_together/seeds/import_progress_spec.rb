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

  it 'keeps the last count for a reload, until a new run clears it', :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    progress.call(3, 7)
    expect(described_class.read(import)).to eq(done: 3, total: 7)

    described_class.clear(import)
    expect(described_class.read(import)).to be_nil
  end

  it 'stops sending after repeated failures, so a dead cable cannot slow the import' do
    allow(Turbo::StreamsChannel).to receive(:broadcast_update_to).and_raise(IOError, 'redis down')

    6.times { progress.call(7, 7) }

    expect(Turbo::StreamsChannel).to have_received(:broadcast_update_to).exactly(3).times
  end

  it 'counts only consecutive failures' do
    calls = 0
    allow(Turbo::StreamsChannel).to receive(:broadcast_update_to) { raise IOError if (calls += 1).odd? }

    8.times { progress.call(9, 9) }

    expect(calls).to eq(8)
  end

  it 'never fails an import when the cable is down' do
    allow(Turbo::StreamsChannel).to receive(:broadcast_update_to).and_raise(IOError, 'redis down')

    expect { progress.call(1, 2) }.not_to raise_error
  end
end
