# frozen_string_literal: true

require 'rails_helper'

# ID-3, ST-2, AP-3: an app asks the provider to sign the person out.
RSpec.describe 'Signing out at the provider', :no_auth do
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:user) { find_or_create_test_user('member@example.test', 'SecureTest123!@#', :user) }
  let(:manager) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:after_logout) { 'https://client.example.test/signed-out' }
  let(:client) do
    create(:better_together_oauth_application, owner: manager.person, platform:, scopes: 'openid',
                                               redirect_uri: 'https://client.example.test/callback',
                                               post_logout_redirect_uris: after_logout)
  end
  let(:path) { "#{BetterTogether.route_scope_path}/api/oauth/end_session" }
  let!(:token) do
    BetterTogether::OauthAccessToken.create!(application: client, resource_owner_id: user.id, scopes: 'openid',
                                             expires_in: 7200)
  end

  before do
    platform.update!(identity_provider_enabled: true)
    login('member@example.test', 'SecureTest123!@#')
  end

  # An ID token as this platform signs them, already expired.
  def id_token_hint(audience: client.uid)
    jwk = BetterTogether::OidcSigningKey.current_for!(platform).jwk
    JWT.encode({ iss: platform.oidc_issuer, aud: audience, sub: user.id, exp: 1.hour.ago.to_i },
               jwk.keypair, 'RS256', kid: jwk.kid)
  end

  def request_params(**overrides)
    { id_token_hint: id_token_hint, post_logout_redirect_uri: after_logout, state: 'bye' }.merge(overrides)
  end

  def signed_in?
    get "/#{I18n.default_locale}/#{BetterTogether.route_scope_path}/settings"
    response.successful?
  end

  it 'asks first, and changes nothing until the person confirms' do
    get path, params: request_params

    expect(response).to have_http_status(:ok)
    expect(parsed_response.at_css('#oidc-end-session-confirm')).to be_present
    expect(token.reload).not_to be_revoked
    policy = response.headers['Content-Security-Policy'] || response.headers['Content-Security-Policy-Report-Only']
    expect(policy[/form-action[^;]*/]).to include('https://client.example.test')
    expect(signed_in?).to be(true)
  end

  it "signs out, withdraws the app's tokens and returns to the registered address with its state" do
    delete path, params: request_params

    expect(response).to redirect_to("#{after_logout}?state=bye")
    expect(token.reload).to be_revoked
    expect(signed_in?).to be(false)
  end

  it 'never sends the person to an address the app has not registered' do
    delete path, params: request_params(post_logout_redirect_uri: 'https://elsewhere.example.test/')

    expect(response).to have_http_status(:ok)
    expect(parsed_response.at_css('#oidc-signed-out')).to be_present
  end

  it 'does not redirect for a token this platform did not sign' do
    forged = JWT.encode({ iss: platform.oidc_issuer, aud: client.uid }, OpenSSL::PKey::RSA.new(2048), 'RS256')

    delete path, params: request_params(id_token_hint: forged)

    expect(response).to have_http_status(:ok)
    expect(token.reload).not_to be_revoked
  end

  it 'does not redirect when client_id names another app than the token' do
    delete path, params: request_params(client_id: 'another-app')

    expect(response).to have_http_status(:ok)
  end

  it 'sends a person who is already signed out straight back' do
    reset!

    get path, params: request_params

    expect(response).to redirect_to("#{after_logout}?state=bye")
  end

  it "turns an app's POST into the confirmation page" do
    post path, params: request_params(state: 'posted')

    expect(response).to have_http_status(:see_other)
    expect(response.location).to include('/oauth/end_session?', 'state=posted')
    expect(response.headers['Set-Cookie'].to_s).not_to include(Rails.application.config.session_options[:key])
    expect(token.reload).not_to be_revoked
  end

  it 'is absent while the provider is off' do
    platform.update!(identity_provider_enabled: false)

    get path

    expect(response).to have_http_status(:not_found)
  end

  it 'is advertised in discovery' do
    get '/.well-known/openid-configuration'

    expect(response.parsed_body['end_session_endpoint']).to eq("#{platform.oidc_issuer}#{path}")
  end
end
