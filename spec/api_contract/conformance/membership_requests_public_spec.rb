# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'API contract conformance, asking to join', :no_auth, type: :request do
  let(:community) { create(:better_together_community, :membership_requests_enabled) }
  let!(:community_platform) { create(:better_together_platform, :membership_requests_enabled, community:) }
  let(:request_data) do
    { type: 'membership_requests',
      attributes: { requestor_name: 'Ada', requestor_email: 'ada@example.test', description: 'May I join?',
                    target_type: 'BetterTogether::Community', target_id: community.id } }
  end

  it 'DOC-4 accepts a membership request without signing in, as documented' do
    post '/api/v1/membership_requests',
         headers: { 'Content-Type' => 'application/vnd.api+json' },
         params: bot_defense_payload(:membership_request_api).merge(data: request_data).to_json

    expect(response).to have_http_status(:created), response.body
  end
end
