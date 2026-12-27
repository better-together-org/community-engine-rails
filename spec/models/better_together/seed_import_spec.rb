# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::SeedImport do
  let(:platform) { create(:better_together_platform) }
  let(:import) { create(:better_together_seed_import, platform:) }

  it 'finds the current import of one platform, ignoring cancelled ones and other platforms', :aggregate_failures do
    import
    create(:better_together_seed_import, platform:, status: 'cancelled')
    other = create(:better_together_seed_import)

    expect(described_class.current_for(platform)).to eq(import)
    expect(described_class.current_for(other.platform)).to eq(other)
  end

  it 'is stalled only when a waiting import was not picked up for an hour', :aggregate_failures do
    expect(import).not_to be_stalled
    import.update_columns(updated_at: 2.hours.ago)
    expect(import).to be_stalled
    import.status = 'completed'
    expect(import).not_to be_stalled
  end

  it 'is never stalled while a job holds its lock, however long it takes', :aggregate_failures do
    import.update_columns(status: 'planting', updated_at: 3.hours.ago)

    import.with_run_lock do
      expect(import).to be_running
      expect(import).not_to be_stalled
    end
    expect(import).to be_stalled
  end

  it 'treats a started import with no job as stalled after a short grace', :aggregate_failures do
    import.update_columns(status: 'planting', updated_at: 5.minutes.ago)
    expect(import).to be_stalled
  end

  it 'goes with its platform' do
    import

    expect { platform.destroy! }.to change { described_class.exists?(import.id) }.to(false)
  end

  it 'never stores a packet world-readable, even on a public service', :aggregate_failures do
    client = stub_s3_storage(public: true)
    BetterTogether::Seeds::DirectUpload.start!(platform, filename: 'packet.tar.gz', byte_size: 10, modified: 1)
    file = Tempfile.new(['packet', '.tar.gz']).tap { |temp| temp.write('packet') && temp.flush }
    uploaded = Rack::Test::UploadedFile.new(file.path, 'application/gzip', true)
    BetterTogether::Seeds::PacketStore.store!(create(:better_together_platform), uploaded)

    writes = client.api_requests.select { |r| %i[create_multipart_upload put_object].include?(r[:operation_name]) }
    expect(writes.size).to eq(2)
    expect(writes.map { |write| write[:params][:acl] }).to all(be_nil)
  end

  it 'keeps a completed import completed' do
    import.update!(status: 'completed')

    expect { import.fail!('late error') }.not_to(change { import.reload.status })
  end

  it 'removes its archive when destroyed, and stays if the archive cannot be removed', :aggregate_failures do
    allow(BetterTogether::Seeds::PacketStore).to receive(:delete).and_raise(IOError, 'storage down')
    expect { import.destroy }.to raise_error(IOError)
    expect(described_class.exists?(import.id)).to be(true)

    allow(BetterTogether::Seeds::PacketStore).to receive(:delete)
    import.destroy
    expect(BetterTogether::Seeds::PacketStore).to have_received(:delete).with(import).twice
  end

  it 'tells open wizard pages to reload when its status changes, and carries no record data' do
    import
    expect(Turbo::StreamsChannel).to receive(:broadcast_refresh_to).with('seed_import_live', platform, :seed_import)

    import.update!(status: 'previewing')
  end

  it 'is ready to plant only when previewed without errors', :aggregate_failures do
    import.update!(status: 'previewed', report: { errors: [] })
    expect(import).to be_ready_to_plant
    import.update!(report: { errors: [{ message: 'broken' }] })
    expect(import).not_to be_ready_to_plant
  end

  it 'removes its archive when cancelled', :aggregate_failures do
    expect(BetterTogether::Seeds::PacketStore).to receive(:delete).with(import)

    import.cancel!

    expect(import).to be_cancelled
    expect(import.storage_key).to be_nil
  end

  describe '.storable_report' do
    let(:report) { { packet: 'demo', records: [{ record: 'page:a' }], errors: Array.new(150, 'e'), warnings: [] } }

    it 'drops the per-record list and caps the problems', :aggregate_failures do
      stored = described_class.storable_report(report)

      expect(stored.keys).to contain_exactly('packet', 'errors', 'warnings')
      expect(stored['errors'].size).to eq(described_class::REPORTED_PROBLEMS)
    end
  end
end
