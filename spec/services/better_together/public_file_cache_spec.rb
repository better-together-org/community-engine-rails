# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::PublicFileCache do
  subject(:cache) { described_class.new(dir:, limit: 250) }

  let(:dir) { Rails.root.join('tmp', "public_file_cache_unit#{ENV.fetch('TEST_ENV_NUMBER', nil)}") }

  before do
    FileUtils.rm_rf(dir)
    FileUtils.mkdir_p(dir)
  end

  after { FileUtils.rm_rf(dir) }

  it 'drops the least recently read pieces when over its limit' do
    %w[old middle new].each_with_index do |name, age|
      File.binwrite(dir.join(name), 'x' * 100)
      File.utime(Time.current.to_time, (10 - age).minutes.ago.to_time, dir.join(name))
    end

    cache.prune

    expect(Dir.children(dir)).to contain_exactly('middle', 'new')
  end

  it 'is off with a limit of zero' do
    blob = instance_double(ActiveStorage::Blob, byte_size: 10)

    expect(described_class.new(dir:, limit: 0).cacheable?(blob)).to be(false)
  end

  it 'skips files already on local disk' do
    blob = instance_double(ActiveStorage::Blob, byte_size: 10, service: ActiveStorage::Blob.service)

    expect(cache.cacheable?(blob)).to be(false)
  end
end
