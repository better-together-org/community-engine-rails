# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Shared cache for public uploads' do
  let(:creator) { create(:better_together_user, :confirmed) }
  let(:privacy) { 'public' }
  let(:body) { "%PDF-1.4 #{'a' * BetterTogether::PublicFileCache::SEGMENT_BYTES}the end" }
  let(:upload) do
    create(:better_together_upload, creator: creator.person, privacy:).tap do |record|
      record.file.attach(io: StringIO.new(body), filename: 'issue.pdf', content_type: 'application/pdf')
    end
  end
  let(:cache_dir) { Rails.root.join('tmp', "public_file_cache_spec#{ENV.fetch('TEST_ENV_NUMBER', nil)}") }
  let(:cache) { BetterTogether::PublicFileCache.new(dir: cache_dir, limit: 10.megabytes) }
  let(:storage_reads) { [] }
  let(:fetch_file) do
    lambda do |headers = {}|
      get better_together.inline_file_path(upload, locale: I18n.default_locale), headers:
    end
  end

  before do
    configure_host_platform
    host! 'www.example.com'
    FileUtils.rm_rf(cache_dir)
    # Test storage is local disk, which the cache skips; treat it as remote here.
    allow(cache).to receive(:remote?).and_return(true)
    allow(BetterTogether::PublicFileCache).to receive(:default).and_return(cache)
    allow(upload.file.blob.service).to receive(:download_chunk).and_wrap_original do |original, key, range|
      storage_reads << range
      original.call(key, range)
    end
  end

  after { FileUtils.rm_rf(cache_dir) }

  it 'reads storage once however many visitors open the file', :aggregate_failures do
    3.times { fetch_file.call }

    expect(response.body.b).to eq(body.b)
    expect(storage_reads.size).to eq(2)
  end

  it 'serves ranges across pieces, fetching only what is asked for', :aggregate_failures do
    fetch_file.call('Range' => 'bytes=0-8')
    expect(response.body).to eq('%PDF-1.4 ')
    expect(storage_reads.size).to eq(1)

    fetch_file.call('Range' => 'bytes=-7')
    expect(response.body).to eq('the end')
    expect(storage_reads.size).to eq(2)
  end

  context 'when the file is private' do
    let(:privacy) { 'private' }

    it 'keeps no copy, even for the person who uploaded it', :aggregate_failures do
      sign_in creator
      fetch_file.call

      expect(response).to have_http_status(:ok)
      expect(Dir.glob(cache_dir.join('**', '*'))).to be_empty
    end
  end

  it 'stops serving the copy to guests once the file is made private' do
    fetch_file.call
    upload.reload.update!(privacy: 'private')

    fetch_file.call

    expect(response.body).not_to include('%PDF')
  end

  it 'removes the copy when the file is deleted' do
    fetch_file.call
    key = upload.file.blob.key

    upload.reload.file.purge

    expect(cache_dir.join(key[0, 2], key)).not_to exist
  end
end
