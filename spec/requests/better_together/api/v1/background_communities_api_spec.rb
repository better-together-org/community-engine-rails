# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Background communities in the API', :no_auth do
  let(:user) { create(:better_together_user, :confirmed) }
  let(:person) { user.person }
  let(:personal) { person.community }
  let(:community) { create(:better_together_community, privacy: 'public') }
  let(:headers) { api_auth_headers(user) }

  before do
    configure_host_platform
    role = BetterTogether::Role.find_default('community_organizer', platform: personal.platform)
    [personal, community].each do |record|
      record.person_community_memberships.find_or_create_by!(member: person, role:) { |m| m.status = 'active' }
    end
  end

  def ids
    Array(JSON.parse(response.body)['data']).map { |row| row['id'] }
  end

  it 'omits them from the community list' do
    get '/api/v1/communities', headers: headers

    expect(ids).to include(community.id)
    expect(ids).not_to include(personal.id)
  end

  it 'still returns one by id' do
    get "/api/v1/communities/#{personal.id}", headers: headers

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig('data', 'id')).to eq(personal.id)
  end

  it "omits them from a person's communities" do
    get "/api/v1/people/#{person.id}/communities", headers: headers

    expect(response).to have_http_status(:ok)
    expect(ids).to include(community.id)
    expect(ids).not_to include(personal.id)
  end
end
