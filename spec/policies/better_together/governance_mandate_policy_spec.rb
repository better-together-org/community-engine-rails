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

  it 'shows a listed holder of a public board to visitors, and hides an unlisted one', :aggregate_failures do
    board.update_columns(privacy: 'public')
    listed = create(:better_together_governance_mandate, listed: true,
                                                         membership: seat(create(:better_together_person)))

    expect(resolved(nil)).to include(listed)
    expect(resolved(nil)).not_to include(mandate)
    expect(described_class.new(nil, mandate).show?).to be(false)
  end
end
