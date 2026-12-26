# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::StorageConfiguration, '#valid? tenant endpoints' do
  let(:platform) { create(:better_together_platform) }

  def configuration(endpoint)
    build(:better_together_storage_configuration, :s3_compatible, platform:, endpoint:)
  end

  %w[http://localhost:3900 http://garage:3900 http://db.internal http://[::ffff:127.0.0.1]:3900
     http://2130706433 http://10.0.0.5:3900].each do |endpoint|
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

  it 'accepts a name that resolves outward' do
    allow(BetterTogether::SafeOutboundHost).to receive(:resolved_addresses).and_return(['93.184.215.14'])

    expect(configuration('https://s3.example.com')).to be_valid
  end
end
