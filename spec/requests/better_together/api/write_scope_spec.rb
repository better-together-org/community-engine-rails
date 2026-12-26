# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'OAuth write scope', :no_auth, :skip_api_contract do
  let(:user) { create(:better_together_user, :confirmed, password: 'SecureTest123!@#') }
  let!(:event) { create(:better_together_event, privacy: 'public', creator: user.person) }
  let(:path) { "/api/v1/events/#{event.id}" }

  def headers_for(scope)
    application = create(:better_together_oauth_application, owner: user.person, scopes: 'read write')
    post '/api/oauth/token', params: { grant_type: 'client_credentials', client_id: application.uid,
                                       client_secret: application.plaintext_secret, scope: }
    { 'Authorization' => "Bearer #{JSON.parse(response.body).fetch('access_token')}",
      'Accept' => 'application/vnd.api+json' }
  end

  it 'lets a read token read but not delete', :aggregate_failures do
    headers = headers_for('read')

    get path, headers: headers
    expect(response).to have_http_status(:ok), response.body

    delete path, headers: headers
    expect(response).to have_http_status(:forbidden), response.body
    expect(BetterTogether::Event.exists?(event.id)).to be(true)
  end

  it 'lets a write token delete' do
    delete path, headers: headers_for('write')

    expect(response).to have_http_status(:no_content), response.body
  end

  it 'leaves signed-in (JWT) requests unaffected' do
    post '/api/auth/sign-in', params: { user: { email: user.email, password: 'SecureTest123!@#' } }, as: :json

    delete path, headers: { 'Authorization' => response.headers['Authorization'], 'Accept' => 'application/vnd.api+json' }

    expect(response).to have_http_status(:no_content), response.body
  end
end
