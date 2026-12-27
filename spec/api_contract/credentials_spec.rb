# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'API contract credentials', :no_auth, :skip_api_contract, type: :request do
  let(:user) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:document) { BetterTogether::ApiContract::Document.new.to_h }

  def oauth_headers
    application = create(:better_together_oauth_application, owner: user.person, scopes: 'read')
    post '/api/oauth/token', params: { grant_type: 'client_credentials', client_id: application.uid,
                                       client_secret: application.plaintext_secret, scope: 'read' }
    { 'Authorization' => "Bearer #{JSON.parse(response.body).fetch('access_token')}",
      'Accept' => 'application/vnd.api+json' }
  end

  it 'DOC-4 offers only the sign-in token where OAuth tokens are turned away', :aggregate_failures do
    headers = oauth_headers

    %w[roles quotas quota_usages quota_balances].each do |name|
      expect(document.dig('paths', "/api/v1/#{name}", 'get', 'security')).to eq([{ 'bearer_auth' => [] }])
      get "/api/v1/#{name}", headers: headers
      expect(response).to have_http_status(:unauthorized), "#{name}: #{response.status}"
    end
  end

  it 'DOC-4 lists each accepted scope as its own alternative' do
    expect(document.dig('paths', '/api/v1/webhook_endpoints', 'get', 'security'))
      .to eq([{ 'bearer_auth' => [] }, { 'oauth2' => ['admin'] }, { 'oauth2' => ['read'] }])
  end
end
