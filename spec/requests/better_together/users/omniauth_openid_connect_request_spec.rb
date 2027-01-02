# frozen_string_literal: true

require 'rails_helper'

# Request phase against a stubbed discovery document: the redirect carries the per-platform client,
# PKCE and a callback URL on the requested platform domain.
RSpec.describe 'OpenID Connect request phase', :no_auth do
  let(:platform) { configure_host_platform }
  let(:issuer) { 'https://idp.example.org' }
  let(:discovery) do
    { issuer:, authorization_endpoint: "#{issuer}/authorize", token_endpoint: "#{issuer}/token",
      userinfo_endpoint: "#{issuer}/userinfo", jwks_uri: "#{issuer}/jwks",
      response_types_supported: ['code'], subject_types_supported: ['public'],
      id_token_signing_alg_values_supported: ['RS256'] }
  end

  before do
    OmniAuth.config.test_mode = false
    domain = ensure_host_platform_domain(platform)
    create(:better_together_platform_identity_provider, platform:, strategy: 'openid_connect',
                                                        provider_platform: nil, issuer:, client_id: 'oidc-client')
      .update!(platform_domains: [domain])
    stub_request(:get, "#{issuer}/.well-known/openid-configuration")
      .to_return(status: 200, body: discovery.to_json, headers: { 'Content-Type' => 'application/json' })
  end

  it 'redirects to the issuer with the platform client id, PKCE and this domain callback', :aggregate_failures do
    post '/users/auth/openid_connect'
    query = Rack::Utils.parse_query(URI.parse(response.location).query)

    expect(response.location).to start_with("#{issuer}/authorize")
    expect(query).to include('client_id' => 'oidc-client', 'code_challenge_method' => 'S256')
    expect(query['redirect_uri']).to end_with('/users/auth/openid_connect/callback')
  end

  def allowed_form_targets
    response.headers['Content-Security-Policy'][/form-action [^;]*/].split
  end

  # Any page can be the one the browser loaded in full before Turbo brought the button in.
  it 'lets forms on every page of the domain follow on to the issuer', :aggregate_failures do
    get better_together.new_user_session_path(locale: I18n.default_locale)
    expect(allowed_form_targets).to include(issuer)

    get "/#{I18n.default_locale}"
    expect(allowed_form_targets).to include(issuer)
  end

  it 'stops allowing an issuer that has been switched off' do
    BetterTogether::PlatformIdentityProvider.find_by!(client_id: 'oidc-client').update!(enabled: false)

    get "/#{I18n.default_locale}"

    expect(allowed_form_targets).not_to include(issuer)
  end

  it 'leaves out an address that would break the header', :aggregate_failures do
    expect(BetterTogether::Oidc::FormAction.web_origin('https://a;b.example.org')).to be_nil
    expect(BetterTogether::Oidc::FormAction.web_origin('https://a,b.example.org')).to be_nil
    expect(BetterTogether::Oidc::FormAction.web_origin('https://id.example.org:8443/x')).to eq('https://id.example.org:8443')
  end

  it 'keeps the other sources when a provider record cannot be read' do
    allow(BetterTogether::IdentityProviderCredentials).to receive(:choices).and_raise(ActiveRecord::Encryption::Errors::Decryption)
    request = ActionDispatch::Request.new(Rack::MockRequest.env_for('http://www.example.com/'))
    request.env[BetterTogether::Oidc::FormAction::LOGOUT_RETURN] = 'https://client.example.test/out'

    sources = BetterTogether::Oidc::FormAction.sources(request)

    expect(sources).to include('https://client.example.test')
    expect(sources).not_to include(issuer)
  end

  it 'does no sign-in source work for a data response', :aggregate_failures do
    request = ActionDispatch::Request.new(Rack::MockRequest.env_for('http://www.example.com/data.json'))
    expect(BetterTogether::IdentityProviderCredentials).not_to receive(:choices)

    expect(BetterTogether::Oidc::FormAction.sources(request)).to eq([])
  end
end
