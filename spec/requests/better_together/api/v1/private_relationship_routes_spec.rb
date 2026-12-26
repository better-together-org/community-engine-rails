# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Another person's memberships over the API", :no_auth do
  let(:viewer) { create(:better_together_user, :confirmed) }
  let(:owner) { create(:better_together_user, :confirmed) }
  let(:community) { create(:better_together_community, privacy: 'public') }
  let(:headers) do
    api_auth_headers(viewer, token: api_sign_in_and_get_token(viewer)).merge('Accept' => 'application/vnd.api+json')
  end

  before do
    create(:better_together_person_community_membership, member: owner.person, joinable: community, status: 'active')
  end

  %w[communities person_community_memberships].each do |relationship|
    ['', 'relationships/'].each do |prefix|
      it "does not list #{prefix}#{relationship} of someone else" do
        get "/api/v1/people/#{owner.person.id}/#{prefix}#{relationship}", headers: headers

        expect(response).to have_http_status(:not_found)
      end
    end
  end

  it 'still lists your own communities' do
    get "/api/v1/people/#{viewer.person.id}/communities", headers: headers

    expect(response).to have_http_status(:ok)
  end
end
