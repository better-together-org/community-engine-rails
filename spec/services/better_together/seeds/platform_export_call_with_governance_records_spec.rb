# frozen_string_literal: true

require 'rails_helper'

# A board's history travels with a platform: every term, how it was held and whether it is listed.
RSpec.describe BetterTogether::Seeds::PlatformExport, '.call with governance records' do
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:dir) { Dir.mktmpdir('governance-packet') }
  let(:board) do
    community = create(:better_together_community, platform:, privacy: 'public')
    community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
  end
  let(:person) { create(:better_together_person) }
  let(:role) { BetterTogether::Role.for_platform(platform).find_by!(identifier: 'governing_body_president') }

  before do
    seat(starts_at: Time.utc(2022, 5, 1, 12), ends_at: Time.utc(2023, 5, 1, 12), status: 'ended', listed: true)
    seat(starts_at: Time.utc(2024, 5, 1, 12, 0, 0, 123_456), ends_at: nil, status: 'active', listed: false)
  end

  after { FileUtils.remove_entry(dir) }

  def seat(listed:, **term)
    membership = BetterTogether::PersonCommunityMembership.create!(joinable: board, member: person, role:, **term)
    BetterTogether::GovernanceMandate.create!(membership:, kind: 'elected', listed:)
  end

  def terms
    BetterTogether::PersonCommunityMembership.where(joinable_id: board.id).order(:starts_at).map do |membership|
      [membership.starts_at, membership.ends_at, membership.status, membership.governance_mandate&.kind,
       membership.governance_mandate&.listed]
    end
  end

  def plant
    BetterTogether::Seeds::Plant.call(path: dir, platform:, apply: true)
  end

  def current_term
    BetterTogether::PersonCommunityMembership.where(joinable_id: board.id, status: 'active').sole
  end

  it 'restores a meeting that has no event, agenda or minutes, then changes nothing on a rerun', :aggregate_failures do
    BetterTogether::GovernanceMeeting.create!(body: board, kind: 'annual', held_on: Date.new(2023, 3, 4),
                                              attendance_count: 21, platform:)
    described_class.call(platform:, destination: dir)
    BetterTogether::GovernanceMeeting.where(body_id: board.id).delete_all

    expect(plant[:errors]).to eq([])
    expect(plant[:errors]).to eq([])
    expect(BetterTogether::GovernanceMeeting.where(body_id: board.id).pluck(:held_on, :attendance_count))
      .to eq([[Date.new(2023, 3, 4), 21]])
  end

  it 'recognises its own terms, and one whose start was since corrected', :aggregate_failures do
    described_class.call(platform:, destination: dir)

    expect(plant[:errors]).to eq([])
    expect(terms.size).to eq(2)

    current_term.update_columns(starts_at: Time.utc(2024, 6, 1, 12))
    expect(plant[:errors]).to eq([])
    expect(terms.size).to eq(2)
  end

  it 'restores both terms of the same office, then changes nothing on a rerun', :aggregate_failures do
    # Packets carry milliseconds, so compare to that precision.
    current_term.update_columns(starts_at: Time.utc(2024, 5, 1, 12, 0, 0, 123_000))
    before_export = terms
    described_class.call(platform:, destination: dir)
    BetterTogether::PersonCommunityMembership.where(joinable_id: board.id).destroy_all

    expect(plant[:errors]).to eq([])
    expect(terms).to eq(before_export)
    expect(plant).to include(created: 0, errors: [])
    expect(terms.size).to eq(2)
  end
end
