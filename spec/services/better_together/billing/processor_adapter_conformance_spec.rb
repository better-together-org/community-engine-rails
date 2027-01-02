# frozen_string_literal: true

require 'rails_helper'
require 'better_together/billing/rspec'

# The shared contract checks every processor extension runs, run here against the in-memory adapter
# so the checks themselves stay honest.
RSpec.describe BetterTogether::Billing::FakeAdapter, '#processor_name' do # rubocop:disable RSpec/SpecFilePathFormat
  let(:adapter) do
    described_class.new(capabilities: %i[checkout portal catalog_sync lookups refunds])
  end
  let(:vendor_event) { { 'id' => 'evt_1', 'type' => 'fake.invoice.paid', 'created' => 1_700_000_000 } }

  it_behaves_like 'a conforming processor adapter'
  it_behaves_like 'an adapter that ingests webhooks'

  context 'with a manual method' do
    let(:adapter) { described_class.new(capabilities: %i[offline_settlement], settlement: :manual) }

    it_behaves_like 'a conforming processor adapter'
  end

  context 'with an adapter that advertises no capabilities yet' do
    let(:adapter) { described_class.new(capabilities: []) }

    it_behaves_like 'a conforming processor adapter'
  end

  context 'when processing an event' do
    let(:context) { BetterTogether::Billing::ProcessorContext.new(platform: BetterTogether::Platform.new, processor: :fake) }
    let(:event) { Struct.new(:id, :payload).new('1', { 'outcome' => 'processed' }) }

    it_behaves_like 'an adapter that processes events idempotently'
  end

  it 'declares methods only for capabilities an adapter may advertise' do
    adapter = BetterTogether::Billing::ProcessorAdapter
    expect(adapter::CAPABILITY_METHODS.keys - adapter::CAPABILITIES).to eq([])
  end
end
