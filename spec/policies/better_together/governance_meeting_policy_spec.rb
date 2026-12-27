# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::GovernanceMeetingPolicy, :skip_host_setup do
  let(:platform) { configure_host_platform }
  let(:board) do
    community = create(:better_together_community, privacy: 'private', platform:)
    community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
  end
  let!(:meeting) do
    create(:better_together_governance_meeting, body: board,
                                                event: create(:better_together_event, platform:))
  end
  let(:user) { create(:better_together_user, :confirmed) }

  before do
    BetterTogether::AccessControlBuilder.seed_data(platform:)
    Current.platform = platform
  end

  after { Current.platform = nil }

  def join(identifier)
    create(:better_together_person_community_membership,
           joinable: board, member: user.person, role: BetterTogether::Role.find_default(identifier, platform:))
  end

  def scoped = described_class::Scope.new(user, BetterTogether::GovernanceMeeting).resolve

  it 'lets the records keeper read and change meetings', :aggregate_failures do
    join('governing_body_records_keeper')

    expect(described_class.new(user, meeting)).to have_attributes(show?: true, update?: true, destroy?: true)
    expect(scoped).to contain_exactly(meeting)
  end

  it 'denies a director and a visitor', :aggregate_failures do
    join('governing_body_director')

    expect(described_class.new(user, meeting)).to have_attributes(show?: false, update?: false)
    expect(scoped).to be_empty
    expect(described_class.new(nil, meeting).show?).to be(false)
  end
end
