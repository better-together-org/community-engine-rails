# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::StorageConfiguration, '#valid? tenant endpoints' do
  let(:platform) { create(:better_together_platform) }

  def configuration(endpoint)
    build(:better_together_storage_configuration, :s3_compatible, platform:, endpoint:)
  end

  %w[http://localhost:3900 http://garage:3900 http://db.internal http://[::ffff:127.0.0.1]:3900
     http://2130706433 http://10.0.0.5:3900 http://[::]:3900].each do |endpoint|
    it "refuses #{endpoint}" do
      record = configuration(endpoint)

      expect(record).not_to be_valid
      expect(record.errors[:endpoint]).to be_present
    end
  end

  it 'refuses a public-looking name that resolves inward, at save and at connect', :aggregate_failures do
    allow(BetterTogether::SafeOutboundHost).to receive(:resolved_addresses).and_return(['192.168.1.4'])
    record = configuration('https://s3.example.com')

    expect(record).not_to be_valid
    expect(BetterTogether::Storage::ConnectionTest.new(record).call.message).to eq('private_endpoint')
  end

  it 'builds no client for a saved name that now resolves inward' do
    record = configuration('https://s3.example.com')
    allow(BetterTogether::SafeOutboundHost).to receive(:resolved_addresses).and_return(['10.0.0.8'])

    expect { record.to_active_storage_config }.to raise_error(BetterTogether::SafeOutboundHost::UnsafeHost)
  end

  it 'does not let a tenant store redirect requests', :aggregate_failures do
    allow(BetterTogether::SafeOutboundHost).to receive(:resolved_addresses).and_return(['93.184.215.14'])

    expect(configuration('https://s3.example.com').to_active_storage_config).to include(follow_redirects: false)
  end

  it 'accepts a name that resolves outward' do
    allow(BetterTogether::SafeOutboundHost).to receive(:resolved_addresses).and_return(['93.184.215.14'])

    expect(configuration('https://s3.example.com')).to be_valid
  end
end
