# frozen_string_literal: true

require 'rails_helper'

# MF-3: where a platform asks its managers for a second factor, they set it up before anything else.
RSpec.describe 'Requiring a second factor of platform managers', :no_auth do
  let(:locale) { I18n.default_locale }
  let(:password) { 'SecureTest123!@#' }
  let(:manager) { create(:user, :confirmed, :platform_manager, password:) }
  let(:member) { create(:user, :confirmed, password:) }
  let(:host) { BetterTogether::Platform.find_by(host: true) }
  let(:setup_page) { "/#{locale}/settings/second-factor" }

  before { host.update!(require_manager_second_factor: true) }
  # The host platform outlives each example, so put the setting back.
  after { host.reload.update!(require_manager_second_factor: false) }

  def enrol(user)
    user.start_second_factor_enrolment!
    user.confirm_second_factor!(ROTP::TOTP.new(user.otp_secret).at(Time.current))
  end

  it 'sends a manager without one to set it up', :aggregate_failures do
    # Not the login helper: it takes the redirect to the setup page for a failed sign-in.
    post "/#{locale}/users/sign-in", params: { user: { email: manager.email, password: } }
    get "/#{locale}/host"

    expect(response).to redirect_to(setup_page)
    get setup_page
    expect(response).to have_http_status(:ok)
  end

  it 'leaves members alone' do
    login(member.email, password)
    get "/#{locale}/settings"

    expect(response).to have_http_status(:ok)
  end

  it 'asks nothing while the platform does not require it' do
    host.update!(require_manager_second_factor: false)
    login(manager.email, password)
    get "/#{locale}/settings"

    expect(response).to have_http_status(:ok)
  end

  it 'asks nothing where factors cannot be stored' do
    allow(BetterTogether::SecondFactorAccount).to receive(:available?).and_return(false)
    login(manager.email, password)
    get "/#{locale}/settings"

    expect(response).to have_http_status(:ok)
  end

  it 'no longer asks once it is set up' do
    enrol(manager)

    expect(BetterTogether::SecondFactorGate.enrolment_due?(manager)).to be(false)
  end

  it 'accepts a trusted provider’s second step' do
    Current.platform = host

    expect(BetterTogether::SecondFactorGate.enrolment_due?(manager, %w[mfa])).to be(false)
  end

  it 'holds the API to the same rule', :aggregate_failures do
    post '/api/auth/sign-in', params: { user: { email: manager.email, password: } }, as: :json
    token = response.headers['Authorization']
    get '/api/v1/people/me', headers: { 'Authorization' => token, 'Accept' => 'application/vnd.api+json' }

    expect(response).to have_http_status(:forbidden)
    expect(response.body).to include('second_factor_enrolment_required')
  end

  context 'with a manager of another platform only' do
    let(:tenant) { create(:better_together_platform, host: false) }
    let(:tenant_manager) { create(:user, :confirmed, password:) }

    before do
      host.update!(require_manager_second_factor: false)
      tenant.update!(require_manager_second_factor: true)
      BetterTogether::PersonPlatformMembership.create!(
        member: tenant_manager.person, joinable: tenant, status: 'active',
        role: BetterTogether::Role.find_by!(identifier: 'platform_manager')
      )
      post "/#{locale}/users/sign-in", params: { user: { email: tenant_manager.email, password: } }
    end

    after { tenant.reload.update!(require_manager_second_factor: false) }

    it 'does not let them turn the requirement off from another domain', :aggregate_failures do
      patch better_together.platform_path(tenant, locale:), params: { platform: { require_manager_second_factor: '0' } }

      expect(response).to redirect_to(setup_page)
      expect(tenant.reload.require_manager_second_factor).to be(true)
    end

    it 'asks for it on the platform acted on, whatever the role there' do
      expect(BetterTogether::SecondFactorGate.enrolment_due?(member, record: tenant)).to be(true)
    end
  end

  it 'stops counting a code once its factor is removed' do
    Current.platform = host

    expect(BetterTogether::SecondFactorGate.enrolment_due?(manager, %w[pwd otp mfa])).to be(true)
  end

  describe 'the API with a session cookie' do
    let(:headers) { { 'Accept' => 'application/vnd.api+json' } }

    before do
      post '/api/auth/sign-in', params: { user: { email: manager.email, password: } }, as: :json
      allow(BetterTogether::SecondFactorGate).to receive(:enrolment_due?).and_call_original
    end

    it 'reads how the session signed in', :aggregate_failures do
      get '/api/v1/people/me', headers: headers

      expect(BetterTogether::SecondFactorGate).to have_received(:enrolment_due?).with(manager, %w[pwd])
      expect(response).to have_http_status(:forbidden)
    end

    it 'ignores the session when a token is sent' do
      token = response.headers['Authorization']
      get '/api/v1/people/me', headers: headers.merge('Authorization' => token)

      expect(BetterTogether::SecondFactorGate).to have_received(:enrolment_due?).with(manager, nil)
    end
  end

  context 'when an app asks the manager to sign in' do
    let(:client) do
      create(:better_together_oauth_application, owner: manager.person, platform: host,
                                                 redirect_uri: 'https://client.example.test/callback',
                                                 scopes: 'openid')
    end
    let(:authorize_params) do
      { response_type: 'code', client_id: client.uid, redirect_uri: client.redirect_uri, scope: 'openid',
        state: 'st', code_challenge: Base64.urlsafe_encode64(Digest::SHA256.digest('v' * 64), padding: false),
        code_challenge_method: 'S256' }
    end
    let(:authorize) { "#{BetterTogether.route_scope_path}/api/oauth/authorize" }

    before do
      host.update!(identity_provider_enabled: true)
      client
      BetterTogether::ChecksRequiredAgreements.unaccepted_required_agreements(manager.person).each do |agreement|
        create(:better_together_agreement_participant, agreement:, participant: manager.person,
                                                       person: manager.person, accepted_at: Time.current)
      end
      post "/#{locale}/users/sign-in", params: { user: { email: manager.email, password: } }
    end

    it 'sends them to set up the second step and issues no code', :aggregate_failures do
      expect do
        get authorize, params: authorize_params
        post authorize, params: authorize_params
      end.not_to change(BetterTogether::OauthAccessGrant, :count)
      expect(response).to redirect_to(setup_page)
    end

    it 'tells a silent request that the person has to act' do
      get authorize, params: authorize_params.merge(prompt: 'none')

      expect(response.location).to start_with(client.redirect_uri).and include('error=interaction_required')
    end
  end

  describe 'the jobs route' do
    let(:request) do
      instance_double(ActionDispatch::Request, env: { 'warden' => instance_double(Warden::Proxy, user: manager) },
                                               session: {})
    end

    before do
      Current.platform = host
      allow(BetterTogether::HostJobsPolicy).to receive(:new)
        .and_return(instance_double(BetterTogether::HostJobsPolicy, show?: true))
    end

    it 'does not match until the second step is set up', :aggregate_failures do
      expect(BetterTogether::HostJobsConstraint.new.matches?(request)).to be(false)
      enrol(manager)
      expect(BetterTogether::HostJobsConstraint.new.matches?(request)).to be(true)
    end
  end

  describe 'MCP' do
    let(:rack_request) do
      instance_double(Rack::Request, env: { 'warden' => instance_double(Warden::Proxy, user: manager) })
    end

    before do
      Current.platform = host
      allow(rack_request).to receive(:respond_to?).with(:env).and_return(true)
    end

    it 'treats the manager as a guest until the second step is set up', :aggregate_failures do
      expect(BetterTogether::Mcp::PunditContext.from_request_or_doorkeeper(rack_request)).to be_guest
      enrol(manager)
      expect(BetterTogether::Mcp::PunditContext.from_request_or_doorkeeper(rack_request)).to be_authenticated
    end
  end
end
