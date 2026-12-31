# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'API settlement_identifier', :no_auth do
  let(:manager) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:headers) { api_auth_headers(manager, token: api_sign_in_and_get_token(manager)) }
  let!(:settlement) { create(:geography_settlement, identifier: 'corner-brook-test') }

  def patch_identifier(type, record, value)
    patch "/api/v1/#{type}/#{record.id}", headers: headers, params: {
      data: { type: type, id: record.id, attributes: { settlement_identifier: value } }
    }.to_json
  end

  { 'communities' => :better_together_community, 'events' => :better_together_event }.each do |type, factory|
    describe "PATCH /api/v1/#{type}/:id" do
      let(:record) { create(factory, creator: manager.person) }

      it 'sets and returns the settlement', :aggregate_failures do
        patch_identifier(type, record, settlement.identifier)

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body).dig('data', 'attributes', 'settlement_identifier')).to eq(settlement.identifier)
        expect(record.reload.location.location).to eq(settlement)
      end

      it 'rejects an unknown identifier', :aggregate_failures do
        patch_identifier(type, record, 'nowhere')

        expect(response).to have_http_status(:unprocessable_content)
        expect(record.reload.location).to be_nil
      end
    end
  end
end
