# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::GovernanceMandatePolicy do
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:board) do
    create(:better_together_community, privacy: 'private').becomes!(BetterTogether::GoverningBody).tap(&:save!)
  end
  let(:keeper) { create(:better_together_user, :confirmed) }
  let(:president) { create(:better_together_user, :confirmed) }
  let!(:mandate) { create(:better_together_governance_mandate, membership: seat(create(:better_together_person))) }

  before do
    BetterTogether::AccessControlBuilder.seed_data(platform:)
    seat(keeper.person, 'governing_body_records_keeper')
    seat(president.person, 'governing_body_president')
  end

  def seat(person, identifier = 'governing_body_director', body: board)
    create(:better_together_person_community_membership,
           joinable: body, member: person, role: BetterTogether::Role.find_default(identifier, platform:))
  end

  def resolved(user)
    described_class::Scope.new(user, BetterTogether::GovernanceMandate).resolve
  end

  it 'lets the records keeper manage a private board', :aggregate_failures do
    policy = described_class.new(keeper, mandate)

    expect([policy.show?, policy.create?, policy.update?, policy.destroy?]).to all(be(true))
    expect(resolved(keeper)).to include(mandate)
  end

  it 'gives an office no power over the records', :aggregate_failures do
    policy = described_class.new(president, mandate)

    expect([policy.create?, policy.update?, policy.destroy?]).to all(be(false))
    expect(resolved(president)).not_to include(mandate)
  end

  it "keeps a keeper's power to their own board" do
    other = create(:better_together_community).becomes!(BetterTogether::GoverningBody).tap(&:save!)
    elsewhere = create(:better_together_governance_mandate,
                       membership: seat(create(:better_together_person), body: other))

    expect(described_class.new(keeper, elsewhere).update?).to be(false)
  end

  it 'leaves a suspended or unapproved holder off the roster', :aggregate_failures do
    board.update_columns(privacy: 'public')
    pending = seat(create(:better_together_person))
    pending.update_columns(status: 'pending')
    mandate = create(:better_together_governance_mandate, listed: true, membership: pending)

    expect(resolved(nil)).not_to include(mandate)
    expect(described_class.new(nil, mandate).show?).to be(false)
  end

  it "gives a steward no power over another platform's board" do
    steward = create(:better_together_user, :confirmed, :platform_manager)
    board.update_columns(privacy: 'public', platform_id: create(:better_together_platform).id)
    mandate = BetterTogether::GovernanceMandate.new(membership: seat(create(:better_together_person)))

    expect(described_class.new(steward, mandate).create?).to be(false)
  end

  it 'needs role management to hand someone the records', :aggregate_failures do
    organizer = create(:better_together_user, :confirmed)
    seat(organizer.person, 'community_organizer')
    secretary = create(:better_together_user, :confirmed)
    seat(secretary.person, 'governing_body_secretary')
    role = BetterTogether::Role.find_default('governing_body_records_keeper', platform:)
    grant = board.person_community_memberships.new(member: create(:better_together_person), role:)

    expect(BetterTogether::PersonCommunityMembershipPolicy.new(organizer, grant).create?).to be(true)
    expect(BetterTogether::PersonCommunityMembershipPolicy.new(secretary, grant).create?).to be(false)
  end

  it 'needs role management to reinstate a keeper', :aggregate_failures do
    ended = seat(create(:better_together_person), 'governing_body_records_keeper')
    ended.update_columns(status: 'suspended')
    member_manager = create(:better_together_user, :confirmed)
    allow(member_manager.person).to receive(:permitted_to?) { |permission, *| permission == 'manage_community_members' }

    expect(BetterTogether::PersonCommunityMembershipPolicy.new(member_manager, ended).reinstate?).to be(false)
  end

  it 'does not give the records by invitation' do
    role = BetterTogether::Role.find_default('governing_body_records_keeper', platform:)
    invitation = build(:better_together_community_invitation, invitable: board, role:)
    invitation.validate

    expect(invitation.errors).to include(:role)
  end

  it 'shows a listed holder of a public board to visitors, and hides an unlisted one', :aggregate_failures do
    board.update_columns(privacy: 'public')
    listed = create(:better_together_governance_mandate, listed: true,
                                                         membership: seat(create(:better_together_person)))

    expect(resolved(nil)).to include(listed)
    expect(resolved(nil)).not_to include(mandate)
    expect(described_class.new(nil, mandate).show?).to be(false)
  end
end
