# frozen_string_literal: true

require 'rails_helper'

# Joining a community yourself grants the default member role at the community's self-service status, nothing more.
RSpec.describe 'Self-join limits', :no_auth do
  let(:user) { create(:better_together_user, :confirmed) }
  let(:headers) { api_auth_headers(user, token: api_sign_in_and_get_token(user)) }
  let(:organizer_role) { BetterTogether::Role.find_by!(identifier: 'community_organizer') }
  let(:member_role) { BetterTogether::Role.find_by!(identifier: 'community_member') }

  def api_join(community, role:, status:, person: user.person)
    post '/api/v1/person_community_memberships', headers:, params: {
      data: {
        type: 'person_community_memberships',
        attributes: { status: },
        relationships: {
          member: { data: { type: 'people', id: person.id } },
          joinable: { data: { type: 'communities', id: community.id } },
          role: { data: { type: 'roles', id: role.id } }
        }
      }
    }.to_json
  end

  def held(community)
    BetterTogether::PersonCommunityMembership.where(joinable: community, member: user.person)
                                             .map { |m| [m.role.identifier, m.status] }
  end

  it 'refuses an organizer role in an open community' do
    community = create(:better_together_community, :open_access)

    api_join(community, role: organizer_role, status: 'active')

    expect(held(community)).to be_empty
  end

  it 'refuses an active membership where joining needs approval' do
    community = create(:better_together_community, :membership_requests_enabled)
    create(:better_together_platform, :membership_requests_enabled, community:)
    expect(community.reload.self_service_membership_status).to eq('pending')

    api_join(community, role: member_role, status: 'active')

    expect(held(community)).to be_empty
  end

  it 'refuses a suspended member who tries to join again' do
    community = create(:better_together_community, :open_access)
    BetterTogether::PersonCommunityMembership.create!(
      joinable: community, member: user.person, role: organizer_role, status: 'suspended'
    )

    api_join(community, role: member_role, status: 'active')

    expect(held(community)).to eq([%w[community_organizer suspended]])
  end

  it 'still lets a person join an open community as a member' do
    community = create(:better_together_community, :open_access)

    api_join(community, role: member_role, status: 'active')

    expect(held(community)).to eq([%w[community_member active]])
  end

  it 'refuses an organizer role through the web form too' do
    community = create(:better_together_community, :open_access)
    configure_host_platform
    login(user.email, user.password)

    post better_together.community_person_community_memberships_path(locale: I18n.default_locale, community_id: community.id),
         params: { person_community_membership: { member_id: user.person.id, role_id: organizer_role.id } }

    expect(held(community)).to be_empty
  end
end
