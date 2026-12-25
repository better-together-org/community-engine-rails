# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Seeds::ExportJob do
  let(:source) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }
  let(:target) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }
  let(:packet_dir) { Dir.mktmpdir('export-job-src') }

  let(:steward) do
    create(:better_together_user, :confirmed).tap do |user|
      role = BetterTogether::Role.find_default('platform_steward', platform: source)
      source.person_platform_memberships.create!(member: user.person, role:, status: 'active')
    end
  end

  before do
    build_packet(packet_dir, records: nav_records)
    BetterTogether::Seeds::Plant.call(path: packet_dir, platform: source, apply: true)
  end

  after do
    FileUtils.remove_entry(packet_dir)
    FileUtils.rm_rf(described_class.directory(source))
  end

  it 'writes a .tar.gz that plants onto another platform and records the outcome', :aggregate_failures do
    described_class.perform_now(source.id, steward.id)

    state = described_class.state(source.reload)
    expect(state).to include(status: 'completed')
    archive = described_class.directory(source).join(state[:file])
    expect(archive).to be_file

    report = BetterTogether::Seeds::Plant.call(path: archive, platform: target, apply: true)
    expect(report[:errors]).to be_blank
    expect(BetterTogether::NavigationItem.where(platform: target, identifier: 'nav-home')).to exist
  end

  it 'keeps only the newest export', :aggregate_failures do
    described_class.perform_now(source.id, steward.id)
    first = described_class.state(source.reload)[:file]
    travel 2.seconds
    described_class.perform_now(source.id, steward.id)

    latest = described_class.state(source.reload)[:file]
    expect(latest).not_to eq(first)
    expect(Dir.children(described_class.directory(source))).to eq([latest])
  end

  it 'refuses a user who may not export the platform', :aggregate_failures do
    stranger = create(:better_together_user, :confirmed)

    expect { described_class.perform_now(source.id, stranger.id) }.to raise_error(Pundit::NotAuthorizedError)
    expect(described_class.state(source.reload)).to include(status: 'failed')
    expect(described_class.directory(source)).not_to exist
  end

  it 'records a failure for a job queued without a requester' do
    expect { described_class.perform_now(source.id) }.to raise_error(ActiveRecord::RecordNotFound)
    expect(described_class.state(source.reload)).to include(status: 'failed')
  end

  it 'records a failure and re-raises' do
    allow(BetterTogether::Seeds::PlatformExport).to receive(:call).and_raise(StandardError, 'boom')

    expect { described_class.perform_now(source.id, steward.id) }.to raise_error(StandardError, 'boom')
    expect(described_class.state(source.reload)).to include(status: 'failed', error: 'boom')
  end
end
