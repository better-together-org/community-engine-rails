# frozen_string_literal: true

require 'rails_helper'

# One real successful request per documented people and membership operation.
RSpec.describe 'API contract conformance, people and membership', :skip_host_setup, type: :request do
  let(:user) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:headers) { api_auth_headers(user) }
  let(:json_headers) { headers.merge('Content-Type' => 'application/json', 'Accept' => 'application/json') }
  let(:community) { create(:better_together_community, creator: user.person, privacy: 'public') }
  let(:membership) { create(:better_together_person_community_membership, joinable: community) }
  let(:other) { create(:better_together_person, privacy: 'public') }

  before { configure_host_platform }

  def data_body(type, attributes, id: nil, relationships: nil)
    { data: { type:, id:, attributes:, relationships: }.compact }.to_json
  end

  it 'DOC-3 lists and shows memberships as documented' do
    membership
    get '/api/v1/person_community_memberships', headers: headers
    expect(response).to have_http_status(:ok), response.body
    get "/api/v1/person_community_memberships/#{membership.id}", headers: headers
    expect(response).to have_http_status(:ok), response.body
  end

  it 'DOC-3 creates a membership as documented' do
    role = BetterTogether::Role.find_by!(identifier: 'community_member')
    # A manager can only add someone who belongs to the platform.
    create(:better_together_person_platform_membership, member: other, joinable: configure_host_platform,
                                                        status: 'active')
    post '/api/v1/person_community_memberships', headers: headers, params: data_body(
      'person_community_memberships', {},
      relationships: { member: { data: { type: 'people', id: other.id } },
                       joinable: { data: { type: 'communities', id: community.id } },
                       role: { data: { type: 'roles', id: role.id } } }
    )
    expect(response).to have_http_status(:created), response.body
  end

  it 'DOC-3 blocks, lists, shows and unblocks a person as documented' do
    post '/api/v1/person_blocks', headers: headers, params: data_body('person_blocks', { blocked_id: other.id })
    expect(response).to have_http_status(:created), response.body
    block = BetterTogether::PersonBlock.find_by!(blocker: user.person, blocked: other)

    get '/api/v1/person_blocks', headers: headers
    expect(response).to have_http_status(:ok), response.body
    get "/api/v1/person_blocks/#{block.id}", headers: headers
    expect(response).to have_http_status(:ok), response.body
    delete "/api/v1/person_blocks/#{block.id}", headers: headers
    expect(response).to have_http_status(:no_content), response.body
  end

  it 'DOC-3 lists and shows invitations as documented' do
    invitation = create(:better_together_invitation, inviter: user.person)
    get '/api/v1/invitations', headers: headers
    expect(response).to have_http_status(:ok), response.body
    get "/api/v1/invitations/#{invitation.id}", headers: headers
    expect(response).to have_http_status(:ok), response.body
  end

  it 'DOC-3 creates an invitation as documented' do
    post '/api/v1/invitations', headers: headers, params: data_body(
      'invitations', { invitee_email: 'invited@example.test', locale: 'en',
                       invitable_type: 'BetterTogether::Community', invitable_id: community.id }
    )
    expect(response).to have_http_status(:created), response.body
  end

  it 'DOC-3 lists, shows and withdraws membership requests as documented' do
    request_record = create(:better_together_joatu_membership_request, creator: user.person, target: community)
    get '/api/v1/membership_requests', headers: headers
    expect(response).to have_http_status(:ok), response.body
    get "/api/v1/membership_requests/#{request_record.id}", headers: headers
    expect(response).to have_http_status(:ok), response.body
    delete "/api/v1/membership_requests/#{request_record.id}", headers: headers
    expect(response).to have_http_status(:no_content), response.body
  end

  it 'DOC-3 exports your data as documented' do
    post '/api/v1/me/data_exports', headers: json_headers
    expect(response).to have_http_status(:created), response.body
    export = user.person.person_data_exports.first
    get '/api/v1/me/data_exports', headers: json_headers
    expect(response).to have_http_status(:ok), response.body
    get "/api/v1/me/data_exports/#{export.id}", headers: json_headers
    expect(response).to have_http_status(:ok), response.body
  end

  it 'DOC-3 requests and withdraws account deletion as documented' do
    post '/api/v1/me/deletion_requests', headers: json_headers, params: { requested_reason: 'Leaving' }.to_json
    expect(response).to have_http_status(:created), response.body
    deletion = user.person.person_deletion_requests.first
    get '/api/v1/me/deletion_requests', headers: json_headers
    expect(response).to have_http_status(:ok), response.body
    delete "/api/v1/me/deletion_requests/#{deletion.id}", headers: json_headers
    expect(response).to have_http_status(:ok), response.body
  end
end
