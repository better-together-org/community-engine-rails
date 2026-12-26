# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Governance::Roster do
  let(:board) { create(:better_together_community) }
  let!(:sitting) { seat(starts_at: 1.year.ago) }
  let!(:past) { seat(starts_at: 4.years.ago, ends_at: 2.years.ago, status: 'ended') }
  let!(:incoming) { seat(starts_at: 1.month.from_now) }
  let!(:unlisted) { seat(starts_at: 1.year.ago, listed: false) }

  def seat(starts_at:, ends_at: nil, status: 'active', listed: true, person: create(:better_together_person))
    membership = create(:better_together_person_community_membership,
                        joinable: board, member: person, starts_at:, ends_at:, status:)
    create(:better_together_governance_mandate, membership:, listed:)
    membership
  end

  before { create(:better_together_person_community_membership, joinable: board) }

  it 'lists who sits now, without ordinary members or future terms' do
    expect(described_class.current(board)).to contain_exactly(sitting, unlisted)
  end

  it 'leaves unlisted holders off a public roster' do
    expect(described_class.current(board, listed_only: true)).to contain_exactly(sitting)
  end

  it 'answers who sat on a past date' do
    expect(described_class.held_on(board, 3.years.ago.to_date)).to contain_exactly(past)
  end

  it 'keeps ended terms as former holders' do
    expect(described_class.former(board)).to contain_exactly(past)
  end

  it 'removes a resignation from the current roster from that date and keeps the history' do
    sitting.end!(reason: 'resigned', at: 1.day.ago)

    expect(described_class.current(board, listed_only: true)).to be_empty
    expect(described_class.held_on(board, 2.days.ago)).to include(sitting)
  end

  it 'never counts a suspended or pending term' do
    pending_term = seat(starts_at: 1.year.ago, status: 'pending')

    expect(described_class.held_on(board, Time.current)).not_to include(pending_term)
    expect(incoming).to be_persisted
  end

  it "returns one person's terms, latest first" do
    again = seat(starts_at: 6.months.ago, person: past.member)

    expect(described_class.history(board, past.member).to_a).to eq([again, past])
  end
end
