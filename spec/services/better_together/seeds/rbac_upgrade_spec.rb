# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable-next RSpec/DescribeClass
RSpec.describe 'Adding the Organizer role to an install seeded before it existed' do
  let(:platform) { BetterTogether::Platform.find_by!(host: true) }
  let(:roles) { BetterTogether::Role.where(platform:, resource_type: 'BetterTogether::Community') }
  let!(:community) { create(:better_together_community, creator: create(:better_together_person)) }

  before do
    configure_host_platform
    community.person_community_memberships.destroy_all
    organizer = roles.find_by!(identifier: 'community_organizer')
    BetterTogether::RoleResourcePermission.where(role_id: organizer.id).delete_all
    BetterTogether::PersonCommunityMembership.where(role_id: organizer.id).delete_all
    organizer.delete
    # Older packets numbered Coordinator where Organizer now sits.
    roles.find_by!(identifier: 'community_coordinator').update_columns(position: 3)
  end

  it 'seeds the role at a free position, with its permissions, then grants it', :aggregate_failures do
    BetterTogether::Communities::CreatorMembershipBackfill.call(apply: true)

    organizer = roles.find_by!(identifier: 'community_organizer')
    expect(organizer.position).not_to eq(3)
    expect(BetterTogether::RoleResourcePermission.where(role_id: organizer.id)).to exist
    expect(community.person_community_memberships.where(member: community.creator, role: organizer)).to exist
  end
end
