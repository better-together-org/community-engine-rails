# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Member names over the API', :no_auth do
  let(:viewer) { create(:better_together_user, :confirmed) }
  let(:hidden) { create(:better_together_user, :confirmed).person }
  let(:community) { create(:better_together_community, privacy: 'public') }
  let(:headers) do
    api_auth_headers(viewer, token: api_sign_in_and_get_token(viewer)).merge('Accept' => 'application/vnd.api+json')
  end

  before do
    hidden.update!(name: 'Quietly Private Person')
    hidden.update_columns(privacy: 'private') # rubocop:disable Rails/SkipsModelValidations
    create(:better_together_person_community_membership, member: hidden, joinable: community, status: 'active')
  end

  ['/members', '?include=members'].each do |suffix|
    it "gives only the id of a private member on #{suffix}" do
      get "/api/v1/communities/#{community.id}#{suffix}", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(hidden.id)
      expect(response.body).not_to include('Quietly Private Person', hidden.slug)
    end
  end

  it 'still names a member whose profile is public' do
    hidden.update_columns(privacy: 'public') # rubocop:disable Rails/SkipsModelValidations

    get "/api/v1/communities/#{community.id}/members", headers: headers

    expect(response.body).to include('Quietly Private Person')
  end
end
