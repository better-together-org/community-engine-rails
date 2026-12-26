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
    seat(starts_at: Time.utc(2024, 5, 1, 12), ends_at: nil, status: 'active', listed: false)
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

  it 'restores both terms of the same office, then changes nothing on a rerun', :aggregate_failures do
    before_export = terms
    described_class.call(platform:, destination: dir)
    BetterTogether::PersonCommunityMembership.where(joinable_id: board.id).destroy_all

    expect(plant[:errors]).to eq([])
    expect(terms).to eq(before_export)
    expect(plant).to include(created: 0, errors: [])
    expect(terms.size).to eq(2)
  end
end
