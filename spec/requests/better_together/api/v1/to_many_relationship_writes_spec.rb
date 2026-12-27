# frozen_string_literal: true

require 'rails_helper'

# Listing existing records in a to-many relationship must not re-point, remove or add them.
RSpec.describe 'API to-many relationship writes', :no_auth do
  let(:user) { create(:better_together_user, :confirmed) }
  let(:headers) { api_auth_headers(user, token: api_sign_in_and_get_token(user)) }
  let(:me) { user.person }
  let(:organizer_role) { BetterTogether::Role.find_by!(identifier: 'community_organizer') }
  let(:community) { create(:better_together_community, privacy: 'public') }
  let(:mine) { create(:better_together_community, creator: me) }
  let!(:theirs) do
    BetterTogether::PersonCommunityMembership.create!(joinable: community, member: create(:better_together_person),
                                                      role: organizer_role, status: 'active')
  end

  def linkage(type, *ids)
    { data: ids.map { |id| { type:, id: } } }
  end

  def patch_resource(type, id, relationships)
    patch "/api/v1/#{type}/#{id}", headers:, params: { data: { type:, id:, relationships: } }.to_json
  end

  def unchanged
    membership = BetterTogether::PersonCommunityMembership.find_by(id: theirs.id)
    membership && [membership.member_id, membership.joinable_id] == [theirs.member_id, theirs.joinable_id]
  end

  it 'does not move a membership to my person' do
    patch_resource('people', me.id,
                   person_community_memberships: linkage('person_community_memberships', theirs.id))

    expect(unchanged).to be(true)
  end

  it 'does not move a membership into a community I organize' do
    patch_resource('communities', mine.id,
                   person_community_memberships: linkage('person_community_memberships', theirs.id))

    expect(unchanged).to be(true)
  end

  it 'does not add people to my community through its members' do
    stranger = create(:better_together_person)

    patch_resource('communities', mine.id, members: linkage('people', stranger.id))

    expect(BetterTogether::PersonCommunityMembership.where(joinable: mine, member: stranger)).to be_empty
  end

  it "does not remove a membership through another community's relationship endpoint" do
    path = "/api/v1/communities/#{community.id}/relationships/person_community_memberships"

    delete path, headers:, params: linkage('person_community_memberships', theirs.id).to_json

    expect(unchanged).to be(true)
  end

  it "does not remove a member through the community's members endpoint" do
    delete "/api/v1/communities/#{community.id}/relationships/members", headers:,
                                                                        params: linkage('people', theirs.member_id).to_json

    expect(unchanged).to be(true)
  end

  it "does not move another conversation's message into a new conversation of mine" do
    message = create(:conversation).messages.first

    post '/api/v1/conversations', headers:, params: {
      data: { type: 'conversations', attributes: { title: 'Mine' },
              relationships: { participants: linkage('people', me.id), messages: linkage('messages', message.id) } }
    }.to_json

    expect(message.reload.conversation.creator_id).not_to eq(me.id)
  end

  it "does not take over another account's login through my person's user link" do
    other = create(:better_together_user, :confirmed)
    other_person = other.person

    patch_resource('people', me.id, user: { data: { type: 'users', id: other.id } })

    expect(BetterTogether::User.find(other.id).person).to eq(other_person)
  end

  it 'does not move a membership in my community into a community I do not organize' do
    membership = BetterTogether::PersonCommunityMembership.create!(joinable: mine, member: create(:better_together_person),
                                                                   role: organizer_role, status: 'active')

    patch_resource('person_community_memberships', membership.id, joinable: { data: { type: 'communities', id: community.id } })

    expect(membership.reload.joinable_id).to eq(mine.id)
  end

  it 'refuses a relationship write outright' do
    post "/api/v1/communities/#{mine.id}/relationships/members", headers:, params: linkage('people', me.id).to_json

    expect(response).to have_http_status(:forbidden)
  end

  it 'still updates a record that carries no to-many relationship' do
    patch "/api/v1/people/#{me.id}", headers:,
                                     params: { data: { type: 'people', id: me.id, attributes: { name: 'Renamed' } } }.to_json

    expect(response).to have_http_status(:ok)
  end
end
