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

  it "asks for consent even when a manager's own app wants to know who the person is", :aggregate_failures do
    expect(client).to be_trusted
    expect { get "#{api}/authorize", params: authorize_params }
      .not_to change(BetterTogether::OauthAccessGrant, :count)

    expect(response).to have_http_status(:ok)
  end

  it "does not ask a manager's own app for consent when it wants no identity scope", :aggregate_failures do
    client.update!(scopes: 'read')

    get "#{api}/authorize", params: authorize_params.merge(scope: 'read')

    expect(response.location).to start_with(redirect_uri)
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

  it 'withdraws tokens when the membership is suspended' do
    membership
    token = exchange(approve).fetch('access_token')
    membership.update!(status: 'suspended')

    expect(BetterTogether::OauthAccessToken.by_token(token)).to be_revoked
  end

  it 'does not let a sign-in token use the API' do
    token = exchange(approve).fetch('access_token')
    reset!

    get "#{BetterTogether.route_scope_path}/api/v1/people/me",
        headers: { 'Authorization' => "Bearer #{token}", 'Accept' => 'application/vnd.api+json' }

    expect(response).to have_http_status(:unauthorized)
  end

  it 'refuses a client that did not register for sign-in' do
    client.update_columns(scopes: '') # rubocop:disable Rails/SkipsModelValidations

    # With no scopes of its own a client holds only the default ones.
    get "#{api}/authorize", params: authorize_params

    expect(response.location).to include('reason=not_registered')
    expect(BetterTogether::OauthAccessGrant.where(application_id: client.id)).to be_empty
  end

  it 'says in the ID token how the person signed in' do
    token = exchange(approve).fetch('id_token')

    expect(decoded(token)).to include('amr' => ['pwd'], 'acr' => 'single')
  end

  it 'keeps the nonce through the consent screen' do
    BetterTogether::PersonPlatformMembership.where(member: manager.person).destroy_all # no longer trusted
    get "#{api}/authorize", params: authorize_params
    form = parsed_response.css('form').find { |f| f.at_css('input[name=_method][value=delete]').nil? }
    fields = form.css('input[type=hidden]').to_h { |input| [input['name'], input['value']] }

    post form['action'], params: fields.except('authenticity_token', '_method')
    code = Rack::Utils.parse_query(URI.parse(response.location).query)['code']

    expect(decoded(exchange(code).fetch('id_token'))).to include('nonce' => 'n-1', 'auth_time' => be_present)
  end

  it 'asks for a fresh sign-in when the client requires one' do
    travel 1.hour do
      get "#{api}/authorize", params: authorize_params.merge(max_age: 60)

      expect(response.location).to include('sign-in')
      expect(response.location).not_to include('code=')
    end
  end

  it 'reports when the approving session signed in, also after a refresh' do
    signed_in = Time.current.to_i
    travel 1.hour do
      tokens = exchange(approve)
      expect(decoded(tokens.fetch('id_token')).fetch('auth_time')).to be_within(60).of(signed_in)

      post "#{api}/token", params: { grant_type: 'refresh_token', refresh_token: tokens.fetch('refresh_token'),
                                     client_id: client.uid, client_secret: client.plaintext_secret || client.secret }
      expect(BetterTogether::OauthAccessToken.by_token(response.parsed_body.fetch('access_token')).auth_time)
        .to be_within(60).of(signed_in)
    end
  end

  it 'ignores a sign-in time sent by the client' do
    post "#{api}/authorize", params: authorize_params.merge(auth_time: 1)
    code = Rack::Utils.parse_query(URI.parse(response.location).query)['code']

    expect(decoded(exchange(code).fetch('id_token')).fetch('auth_time')).to be > 1
  end

  it 'allows the client origin, and only a registered one, to receive the consent form redirect' do
    BetterTogether::PersonPlatformMembership.where(member: manager.person).destroy_all

    get "#{api}/authorize", params: authorize_params

    policy = response.headers['Content-Security-Policy'][/form-action[^;]*/]
    expect(policy).to include('https://client.example.test')

    unregistered = authorize_params.merge(redirect_uri: 'https://evil.example.test/cb')
    expect(BetterTogether::Oidc::FormAction.origin_for("#{api}/authorize?#{unregistered.to_query}")).to be_nil
  end

  it 'keeps a refresh token through a temporary refusal' do
    tokens = exchange(approve)
    refresh = { grant_type: 'refresh_token', refresh_token: tokens.fetch('refresh_token'), client_id: client.uid,
                client_secret: client.plaintext_secret || client.secret }
    platform.update!(identity_provider_enabled: false)
    post "#{api}/token", params: refresh
    expect(response.parsed_body).to include('error' => 'invalid_grant')

    platform.update!(identity_provider_enabled: true)
    post "#{api}/token", params: refresh

    expect(response.parsed_body).to include('access_token')
  end

  context 'when an ineligible person is sent with a prompt' do
    let(:community_id) { create(:better_together_community).id }

    it 'refuses instead of showing consent' do
      get "#{api}/authorize", params: authorize_params.merge(prompt: 'consent')

      expect(response.location).to include('reason=not_a_member')
    end

    it 'answers a silent request to the client' do
      get "#{api}/authorize", params: authorize_params.merge(prompt: 'none')

      expect(response.location).to start_with(redirect_uri)
      expect(response.location).to include('error=interaction_required')
    end
  end

  it 'keeps the person signed in to other apps when they lose one of two roles' do
    membership
    create(:better_together_person_platform_membership, member: user.person, joinable: platform, status: 'active')
    token = exchange(approve).fetch('access_token')
    membership.destroy!

    expect(BetterTogether::OauthAccessToken.by_token(token)).not_to be_revoked
  end

  it 'shows the consent screen in the language of the request' do
    BetterTogether::PersonPlatformMembership.where(member: manager.person).destroy_all

    get "#{api}/authorize", params: authorize_params.merge(locale: 'fr')

    expect(parsed_response.at_css('#oidc-consent-allow')['value']).to eq(I18n.t('better_together.oidc.authorize.allow', locale: :fr))
  end

  it 'submits the agreements form as a full page when it leads back to another app' do
    agreements = "#{BetterTogether.route_scope_path}/en/agreements/status"

    BetterTogether::AgreementParticipant.where(participant: user.person).destroy_all

    get agreements, params: { return_to: "#{api}/authorize?#{authorize_params.to_query}" }

    expect(parsed_response.at_css('form[action*="agreements/status"]')['data-turbo']).to eq('false')
  end

  it 'allows the origin of a loopback app that chose its own port' do
    client.update_columns(redirect_uri: 'http://127.0.0.1/callback') # rubocop:disable Rails/SkipsModelValidations
    url = "#{api}/authorize?#{{ client_id: client.uid, redirect_uri: 'http://127.0.0.1:53817/callback' }.to_query}"

    expect(BetterTogether::Oidc::FormAction.origin_for(url)).to eq('http://127.0.0.1:53817')
  end

  it 'has a label for every scope an app may ask for, in every locale' do
    %i[en es fr uk].each do |locale|
      missing = Doorkeeper.config.scopes.to_a.reject { |s| I18n.exists?("better_together.oidc.authorize.scopes.#{s}", locale) }
      expect(missing).to be_empty
    end
  end

  it 'treats the one signed-in account as the choice when an app asks to choose' do
    get "#{api}/authorize", params: authorize_params.merge(prompt: 'select_account')

    expect(response.location.to_s).not_to include('error=')
  end

  it 'does not ask for a second sign-in after honouring max_age' do
    travel 1.hour do
      get "#{api}/authorize", params: authorize_params.merge(max_age: 0, prompt: 'login consent')

      expect(response.location).to include('sign-in')
      expect(session['user_return_to']).to include('prompt=consent', 'nonce=n-1')
      expect(session['user_return_to']).not_to include('max_age', 'login')
    end
  end

  it 'still lets a sign-in app be renamed after its owner stops managing the platform' do
    BetterTogether::PersonPlatformMembership.where(member: manager.person).destroy_all

    expect(client.reload.update(name: 'Renamed')).to be(true)
    expect(client.update(scopes: 'openid')).to be(false)
    expect(client.reload.update(redirect_uri: 'https://elsewhere.example.test/cb')).to be(false)
  end

  it 'withdraws the tokens of an app with no platform when the host membership ends' do
    membership
    token = exchange(approve).fetch('access_token')
    client.update_columns(platform_id: nil) # rubocop:disable Rails/SkipsModelValidations
    membership.destroy!

    expect(BetterTogether::OauthAccessToken.by_token(token)).to be_revoked
  end

  it 'withdraws tokens when a membership is given an end date in the past' do
    membership
    token = exchange(approve).fetch('access_token')
    membership.update!(starts_at: 2.days.ago, ends_at: 1.day.ago)

    expect(BetterTogether::OauthAccessToken.by_token(token)).to be_revoked
  end

  it 'withdraws tokens when a future end date arrives' do
    membership
    token = exchange(approve).fetch('access_token')
    membership.update!(ends_at: 30.minutes.from_now)

    travel 1.hour do
      BetterTogether::Oidc::RevokeLapsedTokensJob.perform_now(membership.class.name, membership.id)

      expect(BetterTogether::OauthAccessToken.by_token(token)).to be_revoked
    end
  end

  it 'schedules the withdrawal even when the membership is saved again in the same transaction' do
    membership

    expect do
      membership.class.transaction do
        membership.update!(ends_at: 1.day.from_now)
        membership.update!(updated_at: Time.current)
      end
    end.to have_enqueued_job(BetterTogether::Oidc::RevokeLapsedTokensJob)
  end

  it "lets a current manager's edit stand for a client whose owner is no longer one" do
    BetterTogether::PersonPlatformMembership.where(member: manager.person).destroy_all
    other = find_or_create_test_user('steward@example.test', 'SecureTest123!@#', :platform_manager)
    client.reload

    Current.set(person: other.person) do
      expect(client.update(redirect_uri: 'https://moved.example.test/cb')).to be(true)
    end
  end

  context 'when the person is signed out' do
    before { reset! }

    it 'answers a silent request with login_required' do
      get "#{api}/authorize", params: authorize_params.merge(prompt: 'none')

      expect(response.location).to start_with(redirect_uri)
      expect(response.location).to include('error=login_required', 'state=st')
    end

    it 'shows the sign-in page when the provider is off', :aggregate_failures do
      platform.update!(identity_provider_enabled: false)

      get "#{api}/authorize", params: authorize_params.merge(prompt: 'none')

      expect(response.location.to_s).not_to start_with(redirect_uri)
    end

    it 'shows the sign-in page for an app that does not sign people in' do
      client.update_columns(scopes: 'read') # rubocop:disable Rails/SkipsModelValidations

      get "#{api}/authorize", params: authorize_params.merge(prompt: 'none')

      expect(response.location.to_s).not_to start_with(redirect_uri)
    end

    it 'shows the sign-in page for an app of another platform' do
      client.update_columns(platform_id: create(:better_together_platform).id) # rubocop:disable Rails/SkipsModelValidations

      get "#{api}/authorize", params: authorize_params.merge(prompt: 'none')

      expect(response.location.to_s).not_to start_with(redirect_uri)
    end

    it 'rejects none combined with another prompt' do
      get "#{api}/authorize", params: authorize_params.merge(prompt: 'none login')

      expect(response.location).to include('error=invalid_request')
    end

    it 'asks a prompt=login request to sign in only once' do
      get "#{api}/authorize", params: authorize_params.merge(prompt: 'login')

      expect(response.location).to include('/api/oauth/authorize?')
      expect(response.location).not_to include('prompt=login')
    end
  end

  it 'rejects a token on a platform other than the client’s' do
    token = exchange(approve).fetch('access_token')
    client.update_columns(platform_id: create(:better_together_platform).id) # rubocop:disable Rails/SkipsModelValidations

    userinfo(token)

    expect(response).to have_http_status(:unauthorized)
  end
end
