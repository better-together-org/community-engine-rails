# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Geography::Locatable::AddressData do
  let!(:settlement) { create(:geography_settlement, identifier: 'corner-brook-test') }
  let(:address) { { line1: '5 Park Street', city_name: 'Corner Brook' }.to_json }

  { 'a community' => :better_together_community, 'an event' => :better_together_event }.each do |label, factory|
    context "with #{label}" do
      let(:record) { create(factory) }

      [%i[settlement_identifier address_data], %i[address_data settlement_identifier]].each do |order|
        it "moves from a settlement to an address (#{order.first} sent first)" do
          record.update!(settlement_identifier: settlement.identifier)
          values = { settlement_identifier: nil, address_data: address }

          record.update!(order.index_with { |key| values[key] })

          expect(record.reload.location&.location).to be_a(BetterTogether::Address)
        end

        it "moves from an address to a settlement (#{order.first} sent first)" do
          record.update!(address_data: address)
          values = { settlement_identifier: settlement.identifier, address_data: nil }

          record.update!(order.index_with { |key| values[key] })

          expect(record.reload.location&.location).to eq(settlement)
        end
      end

      it 'keeps a street address when the null it reads as is sent back' do
        record.update!(address_data: address)

        record.update!(settlement_identifier: record.settlement_identifier)

        expect(record.reload.location&.location).to be_a(BetterTogether::Address)
      end
    end
  end
end
