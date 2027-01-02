# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Billing::Portal::Open do
  include_context 'with orders fixtures'

  let(:adapter) { BetterTogether::Billing::FakeAdapter.new(capabilities: %i[checkout portal]) }
  let(:return_url) { 'https://example.test/en/billing' }

  def open_portal = described_class.call(platform: host_platform, person: buyer, return_url:)

  context 'when the person pays through a processor with a portal' do
    before { Pay::Customer.create!(owner: buyer, platform: host_platform, processor: 'fake', processor_id: 'cus_1', default: true) }

    it 'is available, and returns the processor address for this person with the return address' do
      expect(described_class.available?(platform: host_platform, person: buyer)).to be(true)
      expect(open_portal).to eq("https://fake.test/portal/#{buyer.id}")
      expect(adapter.calls.map(&:first)).to include(:create_portal_session)
    end

    it 'refuses an address that is not https' do
      allow(adapter).to receive(:create_portal_session).and_return(BetterTogether::Billing::PortalSession.new(url: 'http://x.test'))

      expect { open_portal }.to raise_error(described_class::Unavailable)
    end

    it 'is not available to another person' do
      expect(described_class.available?(platform: host_platform, person: create(:better_together_person))).to be(false)
    end
  end

  context 'when the processor has no portal' do
    let(:adapter) { BetterTogether::Billing::FakeAdapter.new(capabilities: %i[checkout]) }

    before { Pay::Customer.create!(owner: buyer, platform: host_platform, processor: 'fake', processor_id: 'cus_1', default: true) }

    it 'is unavailable' do
      expect(described_class.available?(platform: host_platform, person: buyer)).to be(false)
      expect { open_portal }.to raise_error(described_class::Unavailable)
    end
  end
end
