# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable-next RSpec/DescribeClass
RSpec.describe 'Holding a community role in successive terms' do
  let(:community) { create(:better_together_community) }
  let(:person) { create(:better_together_person) }
  let(:role) { BetterTogether::Role.find_default('community_member', platform: community.platform) }

  def term(starts_at, ends_at)
    community.person_community_memberships.build(member: person, role:, status: 'active', starts_at:, ends_at:)
  end

  before { term(3.years.ago, 1.year.ago).save! }

  it 'allows a later term, and one still to come, without ending the earlier rows', :aggregate_failures do
    expect(term(1.year.ago, 1.year.from_now).save).to be(true)
    expect(term(1.year.from_now, nil).save).to be(true)
    expect(community.person_community_memberships.where(member: person).current.count).to eq(1)
  end

  it 'refuses a term that overlaps one already held', :aggregate_failures do
    overlapping = term(2.years.ago, nil)

    expect(overlapping).not_to be_valid
    expect(overlapping.errors).to be_of_kind(:role_id, :taken)
  end

  it 'leaves the earlier term alone when the creator backfill grants a new one' do
    organizer = BetterTogether::Role.find_default('community_organizer', platform: community.platform)
    community.update!(creator: person)
    community.person_community_memberships.where(member: person, role: organizer).destroy_all
    finished = community.person_community_memberships.create!(member: person, role: organizer, status: 'active',
                                                              starts_at: 2.years.ago, ends_at: 1.year.ago)

    BetterTogether::Communities::CreatorMembershipBackfill.call(apply: true)

    expect(finished.reload.ends_at).to be_past
  end
end
