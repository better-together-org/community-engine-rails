# frozen_string_literal: true

require 'rails_helper'

# ST-1 (provider switch), ST-4 (rotation), AP-3 (per platform), AP-4 (off until switched on)
RSpec.describe 'OpenID Connect discovery', :no_auth do
  let(:platform) { BetterTogether::Platform.find_by(host: true) }

  def enable_provider
    platform.update!(identity_provider_enabled: true)
  end

  describe 'a platform that has not turned the provider on' do
    before { platform.update!(identity_provider_enabled: false) }

    it 'publishes neither metadata nor keys and creates no key' do
      get '/.well-known/openid-configuration'
      expect(response).to have_http_status(:not_found)

      get '/.well-known/jwks.json'
      expect(response).to have_http_status(:not_found)
      expect(BetterTogether::OidcSigningKey.count).to eq(0)
    end
  end

  describe 'a provider platform' do
    before { enable_provider }

    it 'publishes its own issuer and endpoints' do
      get '/.well-known/openid-configuration'
      issuer = platform.oidc_issuer

      expect(response.parsed_body).to include(
        'issuer' => issuer,
        'jwks_uri' => "#{issuer}/.well-known/jwks.json",
        'authorization_endpoint' => "#{issuer}/api/oauth/authorize",
        'token_endpoint' => "#{issuer}/api/oauth/token",
        'id_token_signing_alg_values_supported' => ['RS256']
      )
    end

    it 'publishes public keys only, keeping a superseded key until it is retired' do
      old = BetterTogether::OidcSigningKey.current_for!(platform)
      new_key = BetterTogether::OidcSigningKey.rotate!(platform)
      get '/.well-known/jwks.json'
      keys = response.parsed_body['keys']

      expect(keys.pluck('kid')).to contain_exactly(old.kid, new_key.kid)
      expect(keys.flat_map(&:keys)).not_to include('d', 'p', 'q')
    end

    it 'lets a browser app on any origin read the public documents' do
      get '/.well-known/jwks.json', headers: { 'Origin' => 'https://app.example.test' }

      expect(response.headers['Access-Control-Allow-Origin']).to eq('*')
    end

    it "never publishes another platform's key" do
      other = BetterTogether::OidcSigningKey.current_for!(create(:better_together_platform))
      get '/.well-known/jwks.json'

      expect(response.parsed_body['keys'].pluck('kid')).not_to include(other.kid)
    end

    it 'answers 404 when encryption keys are missing' do
      allow(ActiveRecord::Encryption.config).to receive(:has_primary_key?).and_return(false)
      get '/.well-known/openid-configuration'

      expect(response).to have_http_status(:not_found)
    end
  end
end
