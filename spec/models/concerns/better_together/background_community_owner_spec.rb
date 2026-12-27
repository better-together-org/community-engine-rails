# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::BackgroundCommunityOwner do
  let(:community_class) { BetterTogether::Community }
  let(:person) { create(:better_together_person) }
  let(:personal) { person.community }
  let(:community) { create(:better_together_community) }

  it "treats a person's primary community as background" do
    expect(personal).to be_background
    expect(community_class.background).to include(personal)
    expect(community_class.foreground).to include(community)
    expect(community_class.foreground).not_to include(personal)
  end

  it 'leaves ordinary and new communities in the foreground' do
    expect(community).not_to be_background
    expect(community_class.new).not_to be_background
  end

  it 'never hides the host community, even if a person points at it' do
    host = community_class.host_community || create(:better_together_community, host: true)
    person.update_columns(community_id: host.id)

    expect(host).not_to be_background
    expect(community_class.foreground).to include(host)
  end

  it "never hides a platform's primary community" do
    platform_community = create(:better_together_platform).community
    person.update_columns(community_id: platform_community.id)

    expect(community_class.foreground).to include(platform_community)
  end

  it 'takes host-app owners through the BackgroundCommunityOwner concern' do
    building = create(:better_together_infrastructure_building)
    expect(building.community).not_to be_background

    allow(described_class).to receive(:included_in_models)
      .and_return([BetterTogether::Person, BetterTogether::Infrastructure::Building])

    expect(building.community).to be_background
    expect(community_class.foreground).not_to include(building.community)
  end

  it 'registers Person as an owner' do
    expect(described_class.included_in_models).to include(BetterTogether::Person)
  end

  it 'offers no self-service membership' do
    personal.update_columns(requires_invitation: false, allow_membership_requests: true)

    expect(personal.supports_self_service_membership?).to be false
    expect(personal.membership_requests_enabled?).to be false
  end

  it 'lists a person\'s memberships without background ones, keeping them for access' do
    role = BetterTogether::Role.find_default('community_organizer', platform: personal.platform)
    membership = personal.person_community_memberships.find_or_create_by!(member: person, role:, status: 'active')
    other = community.person_community_memberships.create!(member: person, role:, status: 'active')

    expect(person.listed_community_memberships).to include(other)
    expect(person.listed_community_memberships).not_to include(membership)
    expect(person.listed_communities).not_to include(personal)
    expect(person.member_communities).to include(personal, community)
  end
end
