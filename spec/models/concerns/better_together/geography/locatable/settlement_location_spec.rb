# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Geography::Locatable::SettlementLocation do
  let!(:settlement) { create(:geography_settlement, identifier: 'corner-brook-test') }

  { 'a community' => :better_together_community, 'an event' => :better_together_event }.each do |label, factory|
    context "with #{label}" do
      let(:record) { create(factory) }

      it 'locates the record at the settlement', :aggregate_failures do
        record.update!(settlement_identifier: ' Corner-Brook-Test ')

        expect(record.reload.location.location).to eq(settlement)
        expect(record.settlement_identifier).to eq('corner-brook-test')
      end

      it 'clears the location when blank' do
        record.update!(settlement_identifier: settlement.identifier)
        record.update!(settlement_identifier: nil)

        expect(record.reload.location).to be_nil
      end

      it 'rejects an unknown identifier and keeps the current place', :aggregate_failures do
        record.update!(settlement_identifier: settlement.identifier)

        expect(record.update(settlement_identifier: 'nowhere')).to be(false)
        expect(record.errors[:settlement_identifier]).to be_present
        expect(record.reload.settlement_identifier).to eq(settlement.identifier)
      end
    end
  end

  it 'reads nil for a record located at a street address' do
    community = create(:better_together_community, address_data: { line1: '5 Park Street' }.to_json)

    expect(community.settlement_identifier).to be_nil
  end
end
