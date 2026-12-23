# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Geography::SettlementIdentifier do
  let(:settlement) { create(:geography_settlement) }
  let!(:identifier) { create(:geography_settlement_identifier, settlement:, value: 'Q1') }

  it 'keeps values unique per scheme' do
    expect(build(:geography_settlement_identifier, value: 'Q1')).not_to be_valid
  end

  it 'allows one identifier per scheme on a settlement' do
    expect(build(:geography_settlement_identifier, settlement:, value: 'Q2')).not_to be_valid
  end

  it 'rejects a scheme the host has not registered', :aggregate_failures do
    expect(build(:geography_settlement_identifier, scheme: 'statcan_csd')).not_to be_valid

    allow(BetterTogether).to receive(:settlement_identifier_schemes).and_return(%w[statcan_csd])
    expect(build(:geography_settlement_identifier, scheme: 'statcan_csd')).to be_valid
  end

  it 'finds a settlement by identifier', :aggregate_failures do
    expect(BetterTogether::Geography::Settlement.with_identifier('wikidata', identifier.value)).to eq(settlement)
    expect(settlement.identifier_for('wikidata')).to eq('Q1')
  end
end
