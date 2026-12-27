# frozen_string_literal: true

require 'rails_helper'

# A person's own community keeps its memberships and permissions but is not listed or managed as a community.
RSpec.describe 'Background communities', :as_user do
  let(:locale) { I18n.default_locale }
  let(:user) { BetterTogether::User.find_by(email: 'user@example.test') }
  let(:person) { user.person }
  let(:personal) { person.community }
  let(:community) { create(:better_together_community, privacy: 'public', name: 'Listed Commons') }
  let(:organizer_role) { BetterTogether::Role.find_default('community_organizer', platform: personal.platform) }

  before do
    personal.update!(name: 'Plumbing Nook')
    personal.person_community_memberships.find_or_create_by!(member: person, role: organizer_role) do |membership|
      membership.status = 'active'
    end
    community
  end

  def policy_for(record)
    BetterTogether::CommunityPolicy.new(user, record)
  end

  it 'keeps the access the membership grants' do
    expect(person.permitted_to?('manage_community_settings', personal)).to be true
    expect(policy_for(personal).show?).to be true
    expect(policy_for(personal).create_events?).to be true
    expect(BetterTogether::CommunityPolicy::Scope.new(user, BetterTogether::Community).resolve).to include(personal)
  end

  it 'refuses every management action' do
    policy = policy_for(personal)

    expect(%i[update? edit? destroy? manage_roles? view_members? manage_integrations?].map { |q| policy.public_send(q) })
      .to all(be false)
  end

  it 'is left out of the communities index' do
    get better_together.communities_path(locale:)

    expect(response.body).to include('Listed Commons')
    expect(response.body).not_to include('Plumbing Nook')
  end

  it 'shows its page to its owner without management controls' do
    get better_together.community_path(personal, locale:)

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include(better_together.edit_community_path(personal, locale:))
    expect(response.body).not_to include('id="members-tab"')
    expect(response.body).not_to include('id="roles_and_permissions-tab"')
    expect(response.body).not_to include('addMemberModal')
    expect(response.body).not_to include(I18n.t('better_together.access_modes.heading', default: 'How people join'))
  end

  it 'refuses the edit page and updates' do
    get better_together.edit_community_path(personal, locale:)
    expect(response).not_to have_http_status(:ok)

    patch better_together.community_path(personal, locale:), params: { community: { privacy: 'public' } }
    expect(personal.reload.privacy).to eq('private')
  end

  it 'refuses adding members' do
    other = create(:better_together_person)
    role = BetterTogether::Role.find_default('community_member', platform: personal.platform)

    expect do
      post better_together.community_person_community_memberships_path(personal, locale:),
           params: { person_community_membership: { member_id: other.id, role_id: role.id } }
    end.not_to change(BetterTogether::PersonCommunityMembership, :count)
  end

  it 'refuses invitations' do
    invitation = BetterTogether::CommunityInvitation.new(invitable: personal, inviter: person)

    expect(BetterTogether::CommunityInvitationPolicy.new(user, invitation).create?).to be false
  end

  it 'leaves platform moderation available' do
    manager = BetterTogether::User.find_by(email: 'manager@example.test') ||
              create(:better_together_user, :confirmed, :platform_manager)
    policy = BetterTogether::CommunityPolicy.new(manager, personal)

    expect([policy.suspend?, policy.quarantine?, policy.hide?]).to all(be true)
  end

  it 'is left out of the profile Communities tab' do
    community.person_community_memberships.create!(member: person, role: organizer_role, status: 'active')

    get better_together.person_path(person, locale:)

    tab = Nokogiri::HTML(response.body).at_css('#communities')
    expect(tab.text).to include('Listed Commons')
    expect(tab.text).not_to include('Plumbing Nook')
  end

  context 'as a platform manager', :as_platform_manager do
    let(:user) { BetterTogether::User.find_by(email: 'manager@example.test') }

    it 'is left out of the block resource search' do
      get better_together.resource_search_content_blocks_path(resource_class: 'BetterTogether::Community', locale:),
          headers: { 'Accept' => 'application/json' }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(community.id)
      expect(response.body).not_to include(personal.id)
    end
  end

  it 'is left out of the event host picker' do
    get better_together.available_hosts_events_path(host_type: 'BetterTogether::Community', locale:),
        headers: { 'Accept' => 'application/json' }

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include(personal.id)
  end

  it 'is left out of search results' do
    result = BetterTogether::Search::SearchResult.new(records: [personal, community], suggestions: [],
                                                      status: :ok, backend: :database)
    allow(BetterTogether::Search.backend).to receive(:search).and_return(result)

    get better_together.search_path(q: 'nook', locale:)

    expect(response.body).not_to include('Plumbing Nook')
    expect(response.body).to include('Listed Commons')
  end
end
