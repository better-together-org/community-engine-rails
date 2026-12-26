# frozen_string_literal: true

require 'rails_helper'

# The portability acceptance spec: what one platform owns can be exported and planted on another.
RSpec.describe BetterTogether::Seeds::PlatformExport do
  let(:source) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }
  let(:target) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }
  let(:pdf) { "%PDF-1.4 export blob #{SecureRandom.hex(4)}" }
  let(:packet_dir) { Dir.mktmpdir('seed-source') }
  let(:export_dir) { Dir.mktmpdir('seed-export') }
  let(:export_path) { File.join(export_dir, 'out') }

  def plant_source_packet # rubocop:disable Metrics/AbcSize
    sha = write_blob(packet_dir, pdf)
    records = nav_records.merge(
      upload: [{ 'key' => 'doc', 'attributes' => { 'privacy' => 'public' }, 'translations' => { 'en' => { 'name' => 'Doc' } },
                 'files' => [{ 'attachment' => 'file', 'blob' => "blobs/#{sha}", 'filename' => 'a.pdf',
                               'content_type' => 'application/pdf', 'checksum' => sha }] }],
      redirect: [{ 'key' => 'old', 'attributes' => { 'from_path' => '/old.html', 'to_path' => '/en/new', 'status' => 301 } }]
    )
    build_packet(packet_dir, records:, extra_packet: { 'manifest' => 'MANIFEST.json' })
    write_manifest(packet_dir)
    report = BetterTogether::Seeds::Plant.call(path: packet_dir, platform: source, apply: true)
    raise "source plant failed: #{report[:errors].inspect}" if report[:errors].present?
  end

  before { plant_source_packet }

  after do
    FileUtils.remove_entry(packet_dir)
    FileUtils.remove_entry(export_dir)
  end

  it 'writes a packet that validates and carries every record type the platform owns', :aggregate_failures do
    result = described_class.call(platform: source, destination: export_path)

    expect(result.counts).to include(navigation_area: 1, navigation_item: 2, upload: 1)
    expect(BetterTogether::Seeds::Packet.load(export_path)).to be_valid
    expect(BetterTogether::Seeds::Manifest.load(export_path).verify(export_path)).to be_valid
  end

  it 'plants onto a second platform with the same records, files and navigation tree', :aggregate_failures do
    described_class.call(platform: source, destination: export_path)

    report = BetterTogether::Seeds::Plant.call(path: export_path, platform: target, apply: true)

    expect(report[:errors]).to be_blank
    expect(BetterTogether::NavigationItem.where(platform: target, identifier: %w[nav-home nav-about]).count).to eq(2)
    expect(BetterTogether::NavigationItem.find_by!(platform: target, identifier: 'nav-about').parent.identifier).to eq('nav-home')
    blob = BetterTogether::Upload.find_by!(platform: target, identifier: 'doc').file.blob
    expect(blob.download).to eq(pdf)
    expect(BetterTogether::Redirect.where(platform: target, from_path: '/old.html').count).to eq(1)
  end

  it 'does not export another platform’s records' do
    other_packet = Dir.mktmpdir('seed-other')
    build_packet(other_packet, id: 'other', records: nav_records)
    BetterTogether::Seeds::Plant.call(path: other_packet, platform: target, apply: true)
    FileUtils.remove_entry(other_packet)

    described_class.call(platform: source, destination: export_path)

    keys = YAML.load_file(File.join(export_path, 'records/navigation_item.yml'))['records'].pluck('key')
    expect(keys).to contain_exactly('nav-home', 'nav-about')
  end

  it 'carries a governing body, its link to the community it governs and its offices', :aggregate_failures do
    organisation = create(:better_together_community, platform: source, identifier: 'co-op')
    board = create(:better_together_community, platform: source, identifier: 'co-op-board')
            .becomes!(BetterTogether::GoverningBody)
    board.update!(governed_community: organisation)
    role = BetterTogether::Role.find_default('governing_body_secretary', platform: source)
    person = create(:better_together_person, platform: source)
    BetterTogether::PersonCommunityMembership.create!(joinable: board, member: person, role:, status: 'active')

    described_class.call(platform: source, destination: export_path)
    report = BetterTogether::Seeds::Plant.call(path: export_path, platform: target, apply: true)

    expect(report[:errors]).to be_blank
    moved = BetterTogether::Community.find_by!(platform: target, identifier: 'co-op-board')
    expect(moved).to be_a(BetterTogether::GoverningBody)
    expect(moved.governed_community.identifier).to eq('co-op')
    expect(moved.person_community_memberships.map { |m| m.role.identifier }).to include('governing_body_secretary')
  end

  it "loads the host's models before listing the community types a packet may use" do
    allow(Rails.autoloaders.main).to receive(:eager_load_dir).and_call_original

    expect(BetterTogether::Seeds::DefaultTypes.community_types)
      .to include('BetterTogether::Community', 'BetterTogether::GoverningBody')
    expect(Rails.autoloaders.main).to have_received(:eager_load_dir).with(Rails.root.join('app/models').to_s)
  end

  it 'carries people and their memberships, and nothing that signs anyone in', :aggregate_failures do
    person = create(:better_together_person, platform: source)
    role = BetterTogether::Role.find_default('platform_steward', platform: source)
    BetterTogether::PersonPlatformMembership.create!(joinable: source, member: person, role:, status: 'active')

    described_class.call(platform: source, destination: export_path)
    report = BetterTogether::Seeds::Plant.call(path: export_path, platform: target, apply: true)

    expect(report[:errors]).to be_blank
    moved = BetterTogether::Person.find_by!(platform: target, identifier: person.identifier)
    expect(moved.person_platform_memberships.where(joinable: target).pluck(:status)).to eq(['active'])
    expect(Dir.glob(File.join(export_path, '**/*')).select { |f| File.file?(f) && f.end_with?('.yml') }
              .map { |f| File.read(f) }.join).not_to match(/encrypted_password|password|token/i)
  end

  it 'leaves people out when asked' do
    create(:better_together_person, platform: source)

    result = described_class.call(platform: source, destination: export_path, include_people: false)

    expect(result.counts).not_to include(:person)
  end
end
