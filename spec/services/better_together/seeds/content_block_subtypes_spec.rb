# frozen_string_literal: true

require 'rails_helper'

# Content blocks carry their own fields, files and record references, so a packet can build pages from the
# block palette instead of one Html block, and a full export reproduces them.
RSpec.describe 'Seed packets for content block subtypes' do # rubocop:disable RSpec/DescribeClass
  let(:platform) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }
  let(:target) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }
  let(:dir) { Dir.mktmpdir('seed-blocks') }
  let(:export_dir) { File.join(Dir.mktmpdir('seed-blocks-export'), 'out') }
  let(:png) { Base64.decode64('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==') }
  let(:pdf) { "%PDF-1.4 block spec #{SecureRandom.hex(4)}" }
  let(:png_sha) { write_blob(dir, png) }
  let(:pdf_sha) { write_blob(dir, pdf) }
  let(:image_file) do
    [{ 'attachment' => 'media', 'blob' => "blobs/#{png_sha}", 'filename' => 'poster.png', 'content_type' => 'image/png', 'checksum' => png_sha }]
  end
  let(:records) do
    { upload: [{ 'key' => 'guide', 'attributes' => { 'privacy' => 'public' }, 'translations' => { 'en' => { 'name' => 'Guide' } },
                 'files' => [{ 'attachment' => 'file', 'blob' => "blobs/#{pdf_sha}", 'filename' => 'guide.pdf',
                               'content_type' => 'application/pdf', 'checksum' => pdf_sha }] }],
      content_block: [
        { 'key' => 'poster', 'attributes' => { 'type' => 'BetterTogether::Content::Image', 'privacy' => 'public' },
          'translations' => { 'en' => { 'alt_text' => 'Foray poster', 'caption' => 'Poster' } }, 'files' => image_file.map(&:dup) },
        { 'key' => 'poster-again', 'attributes' => { 'type' => 'BetterTogether::Content::Image', 'privacy' => 'public' },
          'translations' => { 'en' => { 'alt_text' => 'Same poster', 'caption' => 'Again' } }, 'files' => image_file.map(&:dup) },
        { 'key' => 'gallery', 'attributes' => { 'type' => 'BetterTogether::Content::ImageGalleryBlock', 'privacy' => 'public' },
          'refs' => { 'images' => %w[content_block:poster-again content_block:poster] } },
        { 'key' => 'download', 'attributes' => { 'type' => 'BetterTogether::Content::FileDownloadBlock', 'privacy' => 'public' },
          'translations' => { 'en' => { 'label' => 'Guide (PDF)' } }, 'refs' => { 'upload' => 'upload:guide' } }
      ] }
  end

  def plant_packet(path, to: platform, apply: true)
    BetterTogether::Seeds::Plant.call(path:, platform: to, apply:)
  end

  before do
    build_packet(dir, records:, extra_packet: { 'manifest' => 'MANIFEST.json' })
    write_manifest(dir, media_types: { "blobs/#{png_sha}" => 'image/png' })
  end

  after do
    FileUtils.remove_entry(dir)
    FileUtils.rm_rf(File.dirname(export_dir))
    BetterTogether::Seeds::PacketSources.reset!
  end

  it 'plants subtype fields, files and references', :aggregate_failures do
    report = plant_packet(dir)
    expect(report[:errors]).to be_empty

    gallery = BetterTogether::Content::ImageGalleryBlock.find_by!(identifier: 'gallery')
    expect(gallery.images.map(&:caption)).to eq(%w[Again Poster])
    expect(BetterTogether::Content::Image.find_by!(identifier: 'poster').alt_text).to eq('Foray poster')
    expect(BetterTogether::Content::FileDownloadBlock.find_by!(identifier: 'download').upload.identifier).to eq('guide')
  end

  it 'stores a file named by several blocks once', :aggregate_failures do
    plant_packet(dir)
    first, second = %w[poster poster-again].map { |key| BetterTogether::Content::Image.find_by!(identifier: key) }

    expect(first.media.blob).to eq(second.media.blob)
  end

  it 'rejects a field or file the subtype does not declare', :aggregate_failures do
    records[:content_block].first['translations']['en']['label'] = 'nope'
    records[:content_block].first['files'].first['attachment'] = 'cover'
    build_packet(dir, records:, extra_packet: { 'manifest' => 'MANIFEST.json' })
    write_manifest(dir, media_types: { "blobs/#{png_sha}" => 'image/png' })

    messages = plant_packet(dir, apply: false)[:errors].map { |e| e[:message] }

    expect(messages).to include(/label is not translatable/, /cover is not an attachment/)
  end

  it 'rejects a single reference where a list is expected' do
    records[:content_block][2]['refs'] = { 'images' => 'content_block:poster' }
    build_packet(dir, records:, extra_packet: { 'manifest' => 'MANIFEST.json' })
    write_manifest(dir, media_types: { "blobs/#{png_sha}" => 'image/png' })

    expect(plant_packet(dir, apply: false)[:errors].map { |e| e[:message] }).to include(/must be a list/)
  end

  it 'round trips through a full export onto another platform', :aggregate_failures do
    plant_packet(dir)
    BetterTogether::Seeds::PlatformExport.call(platform:, destination: export_path_for_export)
    report = plant_packet(export_dir, to: target)
    expect(report[:errors]).to be_empty

    gallery = BetterTogether::Content::ImageGalleryBlock.find_by!(platform: target, identifier: 'gallery')
    expect(gallery.images.map(&:caption)).to eq(%w[Again Poster])
    expect(gallery.images.map { |i| i.media.blob.id }.uniq.size).to eq(1)
    expect(gallery.images.first.id).not_to eq(BetterTogether::Content::Image.find_by!(platform:, identifier: 'poster-again').id)
  end

  def export_path_for_export
    BetterTogether::Seeds::PacketSources.register_root(File.dirname(export_dir))
    export_dir
  end
end
