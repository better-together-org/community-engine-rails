# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Seeds::Plant do
  let!(:plantings_before) { BetterTogether::SeedPlanting.count }
  let(:platform) { create(:better_together_platform) }
  let(:dir) { Dir.mktmpdir('seed-packet') }
  let(:records) { nav_records }
  let(:mode) { 'add_only' }
  let(:other_options) { {} }

  before { build_packet(dir, mode:, records:, **other_options) }

  after { FileUtils.remove_entry(dir) }

  def plant(apply: true, target: platform)
    described_class.call(path: dir, platform: target, apply:)
  end

  def area_items(target = platform)
    BetterTogether::NavigationItem.where(platform: target).where(identifier: %w[nav-home nav-about])
  end

  describe 'dry run' do
    it 'reports the plan and writes nothing, not even a planting' do
      report = plant(apply: false)

      expect(report).to include(dry_run: true, created: 3, errors: [])
      expect(BetterTogether::NavigationArea.where(platform:, identifier: 'main-nav')).to be_empty
      expect(BetterTogether::SeedPlanting.count).to eq(plantings_before)
    end

    it 'is the default for apply' do
      expect(described_class.call(path: dir, platform:)).to include(dry_run: true)
    end
  end

  describe 'apply' do
    it 'creates records in dependency order with references, translations and positions' do
      report = plant

      expect(report).to include(created: 3, errors: [], dry_run: false)
      home = area_items.find_by(identifier: 'nav-home')
      about = area_items.find_by(identifier: 'nav-about')
      expect(about.parent).to eq(home)
      expect(about.navigation_area.identifier).to eq('main-nav')
      expect(Mobility.with_locale(:fr) { home.title }).to eq('Accueil')
      expect(about.position).to eq(1)
    end

    it 'records a completed planting with per-record provenance' do
      plant

      planting = BetterTogether::SeedPlanting.last
      expect(planting).to be_completed
      expect(planting.platform).to eq(platform)
      expect(planting.result['provenance'].keys).to contain_exactly(
        'navigation_area:main-nav', 'navigation_item:nav-home', 'navigation_item:nav-about'
      )
    end

    it 'reports unchanged on an identical rerun' do
      plant

      expect(plant).to include(created: 0, updated: 0, unchanged: 3, skipped_edited: 0)
    end
  end

  context 'with upsert mode' do
    let(:mode) { 'upsert' }

    it 'updates an unedited planted record when the packet changes' do
      plant
      build_packet(dir, mode:, records: nav_records(title: 'Start'))

      expect(plant).to include(updated: 1, unchanged: 2)
      expect(area_items.find_by(identifier: 'nav-home').title).to eq('Start')
    end

    it 'leaves a steward-edited record alone and says so' do
      plant
      area_items.find_by(identifier: 'nav-home').update!(title: 'Steward title')
      build_packet(dir, mode:, records: nav_records(title: 'Start'))

      report = plant

      expect(report).to include(updated: 0, skipped_edited: 1)
      expect(area_items.find_by(identifier: 'nav-home').title).to eq('Steward title')
    end
  end

  context 'with add_only mode and a changed packet' do
    it 'never touches existing records' do
      plant
      build_packet(dir, mode:, records: nav_records(title: 'Start'))

      expect(plant).to include(updated: 0, skipped_edited: 1)
    end
  end

  context 'with managed mode and a tombstone' do
    let(:mode) { 'managed' }

    it 'deletes only records the packet planted and nobody edited' do
      plant
      build_packet(dir, mode:, records: { navigation_area: nav_records[:navigation_area] },
                        deletes: [{ 'type' => 'navigation_item', 'key' => 'nav-about' }])

      report = plant

      expect(report).to include(deleted: 1)
      expect(area_items.pluck(:identifier)).to eq([]).or contain_exactly('nav-home')
      expect(BetterTogether::NavigationItem.where(platform:, identifier: 'nav-about')).to be_empty
    end

    it 'skips a tombstone for an edited record' do
      plant
      area_items.find_by(identifier: 'nav-about').update!(title: 'Edited')
      build_packet(dir, mode:, records: { navigation_area: nav_records[:navigation_area] },
                        deletes: [{ 'type' => 'navigation_item', 'key' => 'nav-about' }])

      expect(plant).to include(deleted: 0, skipped_edited: 1)
      expect(BetterTogether::NavigationItem.where(platform:, identifier: 'nav-about')).to exist
    end
  end

  context 'with a reference that cannot be resolved' do
    let(:records) do
      list = nav_records
      list[:navigation_item][0]['refs']['navigation_area'] = 'navigation_area:nope'
      list
    end

    it 'fails the plan before any write and names the field' do
      report = plant

      expect(report[:errors]).to include(include(record: 'navigation_item:nav-home', field: '/refs/navigation_area'))
      expect(BetterTogether::NavigationArea.where(platform:, identifier: 'main-nav')).to be_empty
      expect(BetterTogether::SeedPlanting.count).to eq(plantings_before)
    end
  end

  context 'with protected on a type that did not opt in' do
    let(:records) do
      { community: [{ 'key' => 'c1', 'attributes' => { 'protected' => true },
                      'translations' => { 'en' => { 'name' => 'C1' } } }] }
    end

    it 'rejects it' do
      expect(plant[:errors]).to include(include(field: '/attributes/protected'))
    end
  end

  context 'with protected on a type that opted in' do
    let(:records) do
      list = nav_records
      list[:navigation_item][0]['attributes']['protected'] = true
      list
    end

    it 'writes it' do
      plant

      expect(area_items.find_by!(identifier: 'nav-home')).to be_protected
    end
  end

  context 'with a field the registry does not allow' do
    let(:records) do
      list = nav_records
      list[:navigation_item][0]['attributes']['platform_id'] = SecureRandom.uuid
      list
    end

    it 'rejects the record instead of assigning it' do
      expect(plant[:errors]).to include(include(field: '/attributes/platform_id'))
    end
  end

  context 'with a position on a type that has no position column' do
    let(:records) do
      { page: [{ 'key' => 'about', 'position' => 2, 'attributes' => { 'slug' => 'about', 'privacy' => 'public' },
                 'translations' => { 'en' => { 'title' => 'About' } } }] }
    end

    it 'reports it in the plan instead of failing partway through a plant', :aggregate_failures do
      expect(plant(apply: false)[:errors]).to include(include(record: 'page:about', field: '/position'))
      expect { plant }.not_to change(BetterTogether::Page, :count)
      expect(plant[:errors]).not_to be_empty
    end
  end

  context 'with a key the model normalizes when it is written' do
    let(:records) do
      { content_block: [{ 'key' => 'home.body', 'attributes' => { 'type' => 'BetterTogether::Content::RichText' },
                          'translations' => { 'en' => { 'content' => '<p>Hi</p>' } } }] }
    end

    it 'finds the record again on a rerun instead of creating a duplicate', :aggregate_failures do
      expect(plant[:created]).to eq(1)
      second = plant
      expect(second[:errors]).to be_empty
      expect(second[:created]).to eq(0)
    end
  end

  context 'with a record keyed by its parents' do
    let(:records) do
      { page: [{ 'key' => 'about', 'attributes' => { 'slug' => 'about', 'privacy' => 'private' },
                 'translations' => { 'en' => { 'title' => 'About' } } }],
        content_block: [{ 'key' => 'about-body', 'attributes' => { 'type' => 'BetterTogether::Content::RichText' },
                          'translations' => { 'en' => { 'content' => '<p>Hi</p>' } } }],
        page_block: [{ 'key' => 'about/body', 'position' => 0,
                       'refs' => { 'page' => 'page:about', 'block' => 'content_block:about-body' } }] }
    end

    it 'does not duplicate it on a rerun', :aggregate_failures do
      first = nil
      expect { first = plant }.to change(BetterTogether::Content::PageBlock, :count).by(1), -> { first[:errors].inspect }
      expect { expect(plant[:errors]).to be_empty }.not_to change(BetterTogether::Content::PageBlock, :count)
    end

    it 'reports the join row as unchanged on a rerun, in the plan and in the applied report', :aggregate_failures do
      plant
      planned = plant(apply: false)
      applied = plant

      expect(planned).to include(created: 0, unchanged: 3)
      expect(applied).to include(created: 0, unchanged: 3)
      expect(applied[:records]).to include(include(record: 'page_block:about/body', action: :unchanged))
    end
  end

  context 'with an invalid record' do
    let(:records) do
      list = nav_records
      list[:navigation_item][1]['attributes']['url'] = 'javascript:alert(1)'
      list
    end

    it 'reports the model error per record and rolls the whole packet back' do
      report = plant

      expect(report[:errors]).to include(include(record: 'navigation_item:nav-about'))
      expect(report).to include(rolled_back: true, created: 0)
      expect(BetterTogether::NavigationArea.where(platform:, identifier: 'main-nav')).to be_empty
      expect(BetterTogether::SeedPlanting.last).to be_failed
    end
  end

  context 'with a locale the packet does not declare' do
    let(:records) do
      list = nav_records
      list[:navigation_item][0]['translations']['es'] = { 'title' => 'Inicio' }
      list
    end

    it 'fails under the default policy' do
      expect(plant(apply: false)[:errors]).to include(include(field: '/translations/es'))
    end

    context 'when the policy is skip' do
      let(:other_options) { { extra_packet: { 'unsupported_locale_policy' => 'skip' } } }

      it 'drops the locale with a warning' do
        report = plant(apply: false)

        expect(report[:errors]).to be_empty
        expect(report[:warnings]).to include(include(field: '/translations/es'))
      end
    end
  end

  context 'with a packet that declares another platform' do
    let(:other_options) { { extra_packet: { 'target' => { 'platform_identifier' => 'someone-else' } } } }

    it 'refuses to plant on the wrong platform' do
      expect(plant[:errors].first[:message]).to include('targets someone-else')
    end
  end

  context 'with a missing pack dependency' do
    let(:other_options) { { depends: ['core-missing'] } }

    it 'fails closed' do
      expect(plant[:errors].first[:message]).to include('core-missing is not planted')
    end
  end

  context 'with files but no blob transport' do
    let(:records) do
      {
        upload: [{ 'key' => 'doc', 'attributes' => { 'privacy' => 'private' },
                   'files' => [{ 'attachment' => 'file', 'blob' => "blobs/#{'a' * 64}", 'filename' => 'a.pdf',
                                 'content_type' => 'application/pdf', 'checksum' => 'a' * 64 }] }]
      }
    end

    it 'fails closed per record' do
      expect(plant[:errors].first[:message]).to include('no MANIFEST.json')
    end
  end

  context 'with files and blob transport' do
    let(:pdf) { "%PDF-1.4 planted blob #{SecureRandom.hex(4)}" }
    let(:sha) { write_blob(dir, pdf) }
    let(:records) do
      {
        upload: [{ 'key' => 'doc', 'attributes' => { 'privacy' => 'private' },
                   'files' => [{ 'attachment' => 'file', 'blob' => "blobs/#{sha}", 'filename' => 'a.pdf',
                                 'content_type' => 'application/pdf', 'checksum' => sha }] }]
      }
    end
    let(:other_options) { { extra_packet: { 'manifest' => 'MANIFEST.json' } } }

    before do
      sha
      write_manifest(dir)
    end

    it 'stores the blob bytes in the storage service, not only the database row', :aggregate_failures do
      expect(plant[:errors]).to be_blank

      blob = BetterTogether::Upload.where(platform:).last.file.blob
      expect(blob.service.exist?(blob.key)).to be(true)
      expect(blob.download).to eq(pdf)
    end

    it 'records each file for scanning against the platform it was planted into' do # IMP-7
      original = BetterTogether.content_security
      scanning = ActiveSupport::OrderedOptions.new.merge!(enabled: true, engine: 'clamav', fail_mode: 'hold_until_clean',
                                                          enabled_surfaces: %w[uploads attachments])
      BetterTogether.content_security = ActiveSupport::OrderedOptions.new.merge!(malware_scanning: scanning)

      Current.set(platform:) { plant }

      import = BetterTogether::SeedImport.new(platform:)
      expect(import.files_awaiting_scan.map(&:blob)).to eq([BetterTogether::Upload.where(platform:).last.file.blob])
    ensure
      BetterTogether.content_security = original
    end
  end

  context 'with an invalid packet' do
    it 'returns validation errors with file and pointer' do
      File.write(File.join(dir, 'records/navigation_item.yml'),
                 { 'version' => '2.0', 'type' => 'navigation_item', 'records' => [{ 'key' => '!!' }] }.to_yaml)

      expect(plant[:errors]).to include(include(record: 'records/navigation_item.yml !!', field: '/key'))
    end

    it 'rejects a symbolic link inside the packet' do
      File.symlink('/etc/hostname', File.join(dir, 'evil.yml'))

      expect(plant[:errors].first[:message]).to include('symbolic link')
    end
  end
end
