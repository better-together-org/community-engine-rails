# frozen_string_literal: true

require 'rails_helper'

# One real successful request per documented federation operation.
RSpec.describe 'API contract conformance, federation', :no_auth, type: :request do
  let(:locale) { I18n.default_locale }
  let(:source_platform) { BetterTogether::Platform.find_by(host: true) }
  let(:source_hostname) { "source-#{SecureRandom.hex(4)}.example.test" }
  let(:target_platform) { create(:better_together_platform, :community_engine_peer) }
  let(:connection) do
    create(
      :better_together_platform_connection,
      :active,
      source_platform:,
      target_platform:,
      federation_auth_policy: 'api_read',
      allow_linked_content_read_scope: true,
      content_sharing_policy: 'mirror_network_feed',
      share_posts: true,
      allow_identity_scope: true,
      allow_content_read_scope: true
    )
  end

  before do
    source_platform.update!(
      host_url: 'https://primary.example.test',
      privacy: 'public',
      requires_invitation: false
    )

    create(
      :better_together_platform_domain,
      platform: source_platform,
      hostname: source_hostname,
      primary: false,
      active: true
    )

    host! source_hostname
  end

  after do
    source_platform.update_columns(host_url: 'http://www.example.com')
  end

  def federation_token(scope)
    post "/#{locale}/federation/oauth/token", params: {
      grant_type: 'client_credentials', client_id: connection.oauth_client_id,
      client_secret: connection.oauth_client_secret, scope:
    }
    expect(response).to have_http_status(:ok), response.body
    { 'Authorization' => "Bearer #{JSON.parse(response.body)['access_token']}" }
  end

  it 'DOC-3 issues a token and serves the content feed as documented' do
    get "/#{locale}/federation/content_feed", headers: federation_token('content.feed.read')

    expect(response).to have_http_status(:ok), response.body
  end

  it 'DOC-3 serves linked records as documented' do
    get "/#{locale}/federation/linked_seeds", params: { recipient_identifier: SecureRandom.uuid },
                                              headers: federation_token('linked_content.read')

    expect(response).to have_http_status(:ok), response.body
  end
end
