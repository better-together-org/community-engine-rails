# frozen_string_literal: true

require 'rails_helper'

# Broadcasts in seed packets (AC-X3, AC-X4): carried as history, never as something that can still be sent.
RSpec.describe BetterTogether::Seeds::PlatformExport, :notices do
  include ActiveJob::TestHelper

  let(:source) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }
  let(:target) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }
  let(:sender) { create(:better_together_person, platform: source) }
  let(:picked) { create(:better_together_person, platform: source) }
  let(:export_dir) { Dir.mktmpdir('seed-broadcast') }
  let(:export_path) { File.join(export_dir, 'out') }

  before do
    Current.platform = source
    create(:better_together_broadcast, platform: source, sender:, subject: 'Sent notice',
                                       status: 'sent', sent_at: 1.day.ago, recipient_count: 3)
    create(:better_together_broadcast, platform: source, sender:, subject: 'Unsent draft',
                                       audience: { 'person_ids' => [picked.id] })
    create(:better_together_broadcast, platform: source, sender:, subject: 'Waiting',
                                       status: 'scheduled', scheduled_at: 1.hour.from_now)
  end

  after do
    Current.platform = nil
    FileUtils.remove_entry(export_dir)
  end

  def planted
    BetterTogether::Broadcast.where(platform: target).index_by { |broadcast| broadcast.subject.to_s }
  end

  def plant
    BetterTogether::Seeds::Plant.call(path: export_path, platform: target, apply: true)
  end

  it 'plants silently, keeping what was sent and canceling what was not', :aggregate_failures do
    expect(described_class.call(platform: source, destination: export_path).counts).to include(broadcast: 3)

    expect { expect(plant[:errors]).to be_blank }.not_to have_enqueued_job
    expect(planted.transform_values(&:status))
      .to eq('Sent notice' => 'sent', 'Unsent draft' => 'canceled', 'Waiting' => 'canceled')
    expect(planted['Sent notice'].recipient_count).to eq(3)
    expect(planted['Unsent draft'].audience).to be_blank
  end

  it 'plants again without duplicates' do
    described_class.call(platform: source, destination: export_path)

    expect { 2.times { plant } }.to change { BetterTogether::Broadcast.where(platform: target).count }.by(3)
  end

  it 'carries only what the person exporting from the web may view' do
    stranger = create(:better_together_user, :confirmed)

    result = described_class.call(platform: source, destination: export_path, viewer: stranger)

    expect(result.counts).not_to have_key(:broadcast)
  end

  it 'leaves the other platform’s broadcasts out' do
    create(:better_together_broadcast, platform: target, sender: create(:better_together_person, platform: target),
                                       subject: 'Elsewhere')

    expect(described_class.call(platform: source, destination: export_path).counts).to include(broadcast: 3)
  end
end
