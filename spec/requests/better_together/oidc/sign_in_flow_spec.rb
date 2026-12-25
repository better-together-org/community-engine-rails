# frozen_string_literal: true

require 'rails_helper'

# ID-1, ID-2, ST-2, ST-3, AP-3: the authorization code flow of a platform acting as provider.
RSpec.describe 'Signing in to another app', :no_auth do
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:user) { find_or_create_test_user('member@example.test', 'SecureTest123!@#', :user) }
  let(:manager) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:redirect_uri) { 'https://client.example.test/callback' }
  let(:community_id) { nil }
  let(:client) do
    create(:better_together_oauth_application, owner: manager.person, platform:, redirect_uri:, community_id:,
                                               scopes: 'openid email profile')
  end
  let(:verifier) { SecureRandom.hex(32) }
  let(:api) { "#{BetterTogether.route_scope_path}/api/oauth" }
  let(:authorize_params) do
    { response_type: 'code', client_id: client.uid, redirect_uri:, scope: 'openid email profile', state: 'st',
      nonce: 'n-1', code_challenge: Base64.urlsafe_encode64(Digest::SHA256.digest(verifier), padding: false),
      code_challenge_method: 'S256' }
  end

  let(:membership) do
    create(:better_together_person_platform_membership, member: user.person, joinable: platform, status: 'active')
  end

  before do
    platform.update!(identity_provider_enabled: true)
    client
    accept_registration_agreements(user.person)
    login('member@example.test', 'SecureTest123!@#')
  end

  def accept_registration_agreements(person)
    BetterTogether::ChecksRequiredAgreements.unaccepted_required_agreements(person).each do |agreement|
      create(:better_together_agreement_participant, agreement:, participant: person, person:,
                                                     accepted_at: Time.current)
    end
  end

  # Approves the consent screen and returns the authorization code.
  def approve
    post "#{api}/authorize", params: authorize_params
    Rack::Utils.parse_query(URI.parse(response.location).query)['code']
  end

  def exchange(code)
    post "#{api}/token", params: { grant_type: 'authorization_code', code:, redirect_uri:, client_id: client.uid,
                                   client_secret: client.plaintext_secret || client.secret, code_verifier: verifier }
    response.parsed_body
  end

  def userinfo(token)
    get "#{api}/userinfo", headers: { 'Authorization' => "Bearer #{token}" }
  end

  def decoded(id_token)
    keys = BetterTogether::OidcSigningKey.published.where(platform:).map(&:public_jwk)
    JWT.decode(id_token, nil, true, algorithms: ['RS256'], jwks: { keys: }).first
  end

  it 'issues an ID token signed by the platform, with the claims asked for' do
    tokens = exchange(approve)
    claims = decoded(tokens.fetch('id_token'))

    expect(claims).to include('iss' => platform.oidc_issuer, 'aud' => client.uid, 'sub' => user.id, 'nonce' => 'n-1')
    userinfo(tokens.fetch('access_token'))
    expect(response.parsed_body).to include('sub' => user.id, 'email' => user.email, 'email_verified' => true,
                                            'name' => user.person.name)
  end

  context 'when the client is limited to a community the person has not joined' do
    let(:community_id) { create(:better_together_community).id }

    it 'refuses with a plain reason and issues no code' do
      expect { get "#{api}/authorize", params: authorize_params }
        .not_to change(BetterTogether::OauthAccessGrant, :count)

      expect(response.location).to include('sign-in-refused', 'reason=not_a_member')
      follow_redirect!
      expect(response).to have_http_status(:forbidden)
    end
  end

  it 'refuses when the platform has not turned the provider on' do
    platform.update!(identity_provider_enabled: false)

    get "#{api}/authorize", params: authorize_params

    expect(response.location).to include('reason=provider_off')
  end

  it 'refuses a code when the membership is suspended after consent' do
    membership
    code = approve
    membership.update!(status: 'suspended')

    expect(exchange(code)).to include('error' => 'invalid_grant')
  end

  it 'withdraws tokens when the membership ends' do
    membership
    token = exchange(approve).fetch('access_token')
    membership.destroy!

    userinfo(token)

    expect(response).to have_http_status(:unauthorized)
  end

  it 'rejects a token on a platform other than the client’s' do
    token = exchange(approve).fetch('access_token')
    client.update_columns(platform_id: create(:better_together_platform).id) # rubocop:disable Rails/SkipsModelValidations

    userinfo(token)

    expect(response).to have_http_status(:unauthorized)
  end
end
