# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'BetterTogether::Api::V1::PersonCommunityMemberships', :no_auth do
  let(:manager_user) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:manager_person) { manager_user.person }
  let(:manager_token) { api_sign_in_and_get_token(manager_user) }
  let(:manager_headers) { api_auth_headers(manager_user, token: manager_token) }

  let(:regular_user) { create(:better_together_user, :confirmed) }
  let(:regular_token) { api_sign_in_and_get_token(regular_user) }
  let(:regular_headers) { api_auth_headers(regular_user, token: regular_token) }

  let(:jsonapi_headers) { { 'Content-Type' => 'application/vnd.api+json', 'Accept' => 'application/vnd.api+json' } }

  let(:community) { create(:better_together_community) }
  let(:role) { BetterTogether::Role.find_by(identifier: 'community_member') || create(:better_together_role) }
  let(:target_person) do
    # Set directly: opening a claimed profile needs the person's own consent, which this spec is not about.
    regular_user.person.tap { |person| person.update_columns(privacy: 'community') } # rubocop:disable Rails/SkipsModelValidations
  end
  let!(:community_manager_membership) { make_community_organizer(manager_user, community) }

  describe 'GET /api/v1/person_community_memberships' do
    let(:url) { '/api/v1/person_community_memberships' }
    let!(:manager_membership) do
      create(:better_together_person_community_membership,
             member: manager_person, joinable: community, role: role)
    end
    let!(:other_membership) { create(:better_together_person_community_membership) }

    context 'when authenticated as platform manager' do
      before { get url, headers: manager_headers }

      it 'returns success status' do
        expect(response).to have_http_status(:ok)
      end

      it 'returns JSONAPI-formatted data' do
        json = JSON.parse(response.body)
        expect(json).to have_key('data')
        expect(json['data']).to be_an(Array)
      end

      it 'returns all memberships' do
        json = JSON.parse(response.body)
        ids = json['data'].map { |m| m['id'] }

        expect(ids).to include(manager_membership.id)
      end
    end

    context 'when not authenticated' do
      before { get url, headers: jsonapi_headers }

      it 'returns unauthorized status' do
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'GET /api/v1/person_community_memberships/:id' do
    let!(:membership) do
      create(:better_together_person_community_membership,
             member: manager_person, joinable: community, role: role)
    end
    let(:url) { "/api/v1/person_community_memberships/#{membership.id}" }

    context 'when authenticated as platform manager' do
      before { get url, headers: manager_headers }

      it 'returns success status' do
        expect(response).to have_http_status(:ok)
      end

      it 'returns JSONAPI-formatted data' do
        json = JSON.parse(response.body)
        expect(json).to have_key('data')
        expect(json['data']['id']).to eq(membership.id)
      end

      it 'returns membership attributes' do
        json = JSON.parse(response.body)
        attrs = json['data']['attributes']

        expect(attrs).to have_key('status')
      end
    end
  end

  describe 'POST /api/v1/person_community_memberships' do
    let(:url) { '/api/v1/person_community_memberships' }
    let(:payload) do
      {
        data: {
          type: 'person_community_memberships',
          attributes: { status: 'active' },
          relationships: {
            member: { data: { type: 'people', id: target_person.id } },
            joinable: { data: { type: 'communities', id: community.id } },
            role: { data: { type: 'roles', id: role.id } }
          }
        }
      }.to_json
    end

    context 'when authenticated as platform manager' do
      before do
        # Platform managers pick from the platform's members.
        create(:better_together_person_platform_membership,
               member: target_person, joinable: BetterTogether::Platform.find_by!(host: true), status: 'active')
        post url, params: payload, headers: manager_headers
      end

      it 'returns created status' do
        expect(response).to have_http_status(:created)
      end

      it 'returns the created membership' do
        json = JSON.parse(response.body)
        expect(json['data']['type']).to eq('person_community_memberships')
        expect(json['data']['attributes']['status']).to eq('active')
      end
    end

    context 'when an organizer adds a person they may not see' do
      let(:target_person) { create(:better_together_person) }
      let!(:community_manager_membership) { make_community_organizer(regular_user, community) }

      it 'creates nothing' do
        expect { post url, params: payload, headers: regular_headers }
          .not_to change(BetterTogether::PersonCommunityMembership, :count)
      end
    end

    context 'when an organizer adds a person they may see' do
      let(:target_person) { create(:better_together_person, privacy: 'public') }
      let!(:community_manager_membership) { make_community_organizer(regular_user, community) }

      it 'creates the membership' do
        post url, params: payload, headers: regular_headers

        expect(response).to have_http_status(:created)
      end
    end

    context 'when not authenticated' do
      before { post url, params: payload, headers: jsonapi_headers }

      it 'returns unauthorized status' do
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'what a community organizer can read' do
    let(:organizer_user) { create(:better_together_user, :confirmed) }
    let(:organizer_headers) { api_auth_headers(organizer_user, token: api_sign_in_and_get_token(organizer_user)) }
    let!(:managed_membership) do
      create(:better_together_person_community_membership, member: target_person, joinable: community, role: role)
    end
    let!(:unrelated_membership) { create(:better_together_person_community_membership) }

    before { make_community_organizer(organizer_user, community) }

    it 'lists the memberships of the communities they manage and no others', :aggregate_failures do
      get '/api/v1/person_community_memberships', headers: organizer_headers

      ids = JSON.parse(response.body).fetch('data').pluck('id')
      expect(ids).to include(managed_membership.id)
      expect(ids).not_to include(unrelated_membership.id)
    end

    it 'does not show a membership from a community they do not manage' do
      get "/api/v1/person_community_memberships/#{unrelated_membership.id}", headers: organizer_headers

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'GET /api/v1/people/:person_id/relationships/communities' do
    let!(:membership) do
      create(:better_together_person_community_membership,
             member: target_person, joinable: community, role: role)
    end
    let(:url) { "/api/v1/people/#{target_person.id}/relationships/communities" }

    context 'when authenticated' do
      before { get url, headers: regular_headers }

      it 'returns success status' do
        expect(response).to have_http_status(:ok)
      end

      it 'returns community resource linkage' do
        json = JSON.parse(response.body)
        ids = Array(json['data']).map { |d| d['id'] }
        expect(ids).to include(community.id)
      end
    end
  end

  describe 'GET /api/v1/communities/:community_id/relationships/members' do
    let!(:membership) do
      create(:better_together_person_community_membership,
             member: target_person, joinable: community, role: role)
    end
    let(:url) { "/api/v1/communities/#{community.id}/relationships/members" }

    context 'when authenticated' do
      before { get url, headers: manager_headers }

      it 'returns success status' do
        expect(response).to have_http_status(:ok)
      end

      it 'returns person resource linkage' do
        json = JSON.parse(response.body)
        ids = Array(json['data']).map { |d| d['id'] }
        expect(ids).to include(target_person.id)
      end
    end
  end

  describe BetterTogether::Api::V1::PersonCommunityMembershipResource do
    let(:user) { create(:better_together_user, :confirmed, :platform_manager) }
    let(:platform) { configure_host_platform }
    let(:community) { create(:better_together_community, platform:) }
    let(:other_community) { create(:better_together_community, platform:) }
    let(:role) { BetterTogether::Role.find_by(identifier: 'community_member') || create(:better_together_role) }

    it 'scopes records to the nested community without filtering on a nonexistent joinable_type column' do
      inside = create(:better_together_person_community_membership, joinable: community, role:)
      outside = create(:better_together_person_community_membership, joinable: other_community, role:)
      Current.platform = platform
      context = { current_user: user, current_person: user.person, community_id: community.id.to_s }

      records = described_class.records(context:)

      expect(records.to_a).to include(inside)
      expect(records.to_a).not_to include(outside)
    end
  end
end
