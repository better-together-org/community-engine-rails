# frozen_string_literal: true

require 'rails_helper'

# One real successful request per documented OAuth, mail relay and metrics operation.
RSpec.describe 'API contract conformance, OAuth, mail and metrics', :skip_host_setup, type: :request do
  let(:user) { create(:better_together_user, :confirmed) }
  let(:headers) { api_auth_headers(user).merge('Content-Type' => 'application/json', 'Accept' => 'application/json') }
  let(:application) { create(:better_together_oauth_application, owner: user.person) }
  let(:client) { { client_id: application.uid, client_secret: application.plaintext_secret || application.secret } }
  let(:locale) { I18n.default_locale }

  before { configure_host_platform }

  def access_token
    post '/api/oauth/token', params: client.merge(grant_type: 'client_credentials')
    expect(response).to have_http_status(:ok), response.body
    JSON.parse(response.body)['access_token']
  end

  it 'DOC-3 issues, inspects and revokes a token as documented' do # rubocop:disable RSpec/ExampleLength
    token = access_token
    get '/api/oauth/token/info', headers: { 'Authorization' => "Bearer #{token}" }
    expect(response).to have_http_status(:ok), response.body
    post '/api/oauth/introspect', params: client.merge(token:)
    expect(response).to have_http_status(:ok), response.body
    post '/api/oauth/revoke', params: client.merge(token:)
    expect(response).to have_http_status(:ok), response.body
  end

  it 'DOC-3 manages your own applications as documented' do # rubocop:disable RSpec/ExampleLength
    body = { oauth_application: { name: 'Documented', redirect_uri: 'https://example.test/cb', scopes: 'read',
                                  confidential: true } }.to_json
    post '/api/oauth_applications', headers: headers, params: body
    expect(response).to have_http_status(:created), response.body
    id = JSON.parse(response.body).dig('application', 'id')
    get '/api/oauth_applications', headers: headers
    expect(response).to have_http_status(:ok), response.body
    get "/api/oauth_applications/#{id}", headers: headers
    expect(response).to have_http_status(:ok), response.body
    patch "/api/oauth_applications/#{id}", headers: headers, params: { oauth_application: { name: 'Renamed' } }.to_json
    expect(response).to have_http_status(:ok), response.body
    delete "/api/oauth_applications/#{id}", headers: headers
    expect(response).to have_http_status(:no_content), response.body
  end

  it "keeps another person's application from you" do
    other = create(:better_together_oauth_application, owner: create(:better_together_person))
    get "/api/oauth_applications/#{other.id}", headers: headers
    expect(response).to have_http_status(:not_found)
  end

  it 'DOC-3 relays an email as documented' do
    allow(BetterTogether).to receive(:inbound_email_password).and_return('relay-secret')
    message = Mail.new(from: 'a@example.test', to: 'b@example.test', subject: 'Hi', body: 'Hello').to_s

    post '/inbound-email/relay', params: message, headers: {
      'CONTENT_TYPE' => 'message/rfc822',
      'HTTP_AUTHORIZATION' => ActionController::HttpAuthentication::Basic.encode_credentials('actionmailbox', 'relay-secret')
    }

    expect(response).to have_http_status(:no_content), response.body
  end

  it 'DOC-3 records page tracking calls as documented' do
    page = create(:better_together_page)
    {
      link_clicks: { url: 'https://example.test/a', page_url: 'https://example.test/b' },
      page_views: { viewable_type: page.class.name, viewable_id: page.id },
      search_queries: { query: 'garden', results_count: 2 },
      shares: { platform: BetterTogether::Metrics::Share::SHAREABLE_PLATFORMS.first, url: 'https://example.test/a' }
    }.each do |name, params|
      post "/#{locale}/metrics/#{name}", params: params
      expect(response).to have_http_status(:ok), response.body
    end
  end
end
