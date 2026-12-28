# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'API access gates', :no_auth, :skip_api_contract do
  it 'matches the rate limits to the routed auth paths', :aggregate_failures do
    { 'api_logins/ip' => '/api/auth/sign-in', 'api_registrations/ip' => '/api/auth/sign-up',
      'api_password_resets/ip' => '/api/auth/password', 'api_confirmations/ip' => '/api/auth/confirmation' }
      .each do |name, path|
        request = Rack::Attack::Request.new(Rack::MockRequest.env_for(path, method: 'POST', 'REMOTE_ADDR' => '203.0.113.9'))
        expect(Rack::Attack.throttles.fetch(name).block.call(request)).to eq('203.0.113.9'), name
      end
  end

  it 'refuses OAuth application management when developer settings are off' do
    user = create(:better_together_user, :confirmed, password: 'SecureTest123!@#')
    post '/api/auth/sign-in', params: { user: { email: user.email, password: 'SecureTest123!@#' } }, as: :json
    token = response.headers['Authorization']
    allow(BetterTogether::OauthApplicationPolicy).to receive(:new).and_wrap_original do |original, *args|
      original.call(*args).tap { |policy| allow(policy).to receive(:developer_settings_enabled?).and_return(false) }
    end

    post '/api/oauth_applications', headers: { 'Authorization' => token, 'Accept' => 'application/json' }, as: :json,
                                    params: { oauth_application: { name: 'X', scopes: 'read',
                                                                   redirect_uri: 'https://a.example/cb' } }

    expect(response).not_to have_http_status(:created)
    expect(BetterTogether::OauthApplication.where(owner: user.person)).to be_empty
  end
end
