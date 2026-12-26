# frozen_string_literal: true

require 'rails_helper'

# Refusals and removals that the per-endpoint specs do not otherwise reach.
RSpec.describe 'API refusals and removals', :no_auth do # rubocop:disable RSpec/DescribeClass
  let(:user) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:headers) { api_auth_headers(user) }

  before do
    BetterTogether::Agreement.find_or_create_by!(identifier: BetterTogether::PublicVisibilityGate::AGREEMENT_IDENTIFIER)
  end

  it 'refuses a token request from an unknown client' do
    post '/api/oauth/token', params: { grant_type: 'client_credentials', client_id: 'nobody', client_secret: 'wrong' }

    expect(response).to have_http_status(:unauthorized)
  end

  it 'refuses to sign out without a token' do
    delete '/api/auth/sign-out', headers: { 'Accept' => 'application/json' }

    expect(response).to have_http_status(:unauthorized)
  end

  # These writes need a CSRF token outside tests, so they are listed in gaps.yml for API clients.
  it 'registers and removes an OAuth application', :aggregate_failures do
    post '/api/oauth_applications', headers: headers.merge('Accept' => 'application/json'), as: :json,
                                    params: { oauth_application: { name: 'Sync', scopes: 'read',
                                                                   redirect_uri: 'https://app.example.com/callback' } }
    expect(response).to have_http_status(:created), response.body

    delete "/api/oauth_applications/#{BetterTogether::OauthApplication.order(:created_at).last.id}",
           headers: headers.merge('Accept' => 'application/json')
    expect(response).to have_http_status(:no_content)
  end

  %w[events posts].each do |resource|
    it "answers not found for an unknown #{resource.singularize}" do
      get "/api/v1/#{resource}/#{SecureRandom.uuid}", headers: headers

      expect(response).to have_http_status(:not_found)
    end
  end

  it 'deletes your own event' do
    event = create(:better_together_event, privacy: 'public', creator: user.person)

    delete "/api/v1/events/#{event.id}", headers: headers

    expect(response).to have_http_status(:no_content)
  end

  it 'deletes your own post' do
    record = create(:better_together_post, privacy: 'public', published_at: 1.day.ago, author: user.person)

    delete "/api/v1/posts/#{record.id}", headers: headers

    expect(response).to have_http_status(:no_content)
  end
end
