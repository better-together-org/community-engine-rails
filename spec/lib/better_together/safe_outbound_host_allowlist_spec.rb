# frozen_string_literal: true

require 'rails_helper'

# ID-4, AP-4: private issuers are refused unless an operator has listed the exact host.
RSpec.describe BetterTogether::SafeOutboundHost, :skip_host_setup do
  around do |example|
    previous = ENV.fetch(described_class::ALLOWLIST_ENV, nil)
    ENV[described_class::ALLOWLIST_ENV] = listed
    example.run
  ensure
    ENV[described_class::ALLOWLIST_ENV] = previous
  end

  before do
    allow(Resolv).to receive(:getaddresses).and_return(['10.0.0.5'])
  end

  context 'with nothing listed' do
    let(:listed) { nil }

    it 'refuses a private host' do
      expect(described_class.public_host?('issuer.internal.test')).to be(false)
    end
  end

  context 'with a host listed' do
    let(:listed) { 'issuer.internal.test, other.internal.test' }

    it 'admits exactly that host, whatever its letter case' do
      expect(described_class.public_host?('Issuer.Internal.Test.')).to be(true)
    end

    it 'refuses a subdomain and a look-alike' do
      expect(described_class.public_host?('a.issuer.internal.test')).to be(false)
      expect(described_class.public_host?('issuer.internal.test.evil.test')).to be(false)
    end

    it 'records that the list was used' do
      allow(Rails.logger).to receive(:info)

      described_class.public_host?('issuer.internal.test')

      expect(Rails.logger).to have_received(:info).with(/admitted by/)
    end

    it 'still refuses a listed host that resolves to a metadata address' do
      %w[169.254.169.254 fd00:ec2::254 fd20:ce::254 100.100.100.200 192.0.0.192].each do |address|
        allow(Resolv).to receive(:getaddresses).and_return([address])

        expect(described_class.public_host?('issuer.internal.test')).to be(false), address
      end
    end

    it 'sends requests to a listed host over https on port 443 only' do
      stack = Faraday.new do |f|
        f.use described_class::Guard
        f.adapter(:test) { |s| s.get('/x') { [200, {}, 'ok'] } }
      end

      expect(stack.get('https://issuer.internal.test/x').body).to eq('ok')
      %w[http://issuer.internal.test/x https://issuer.internal.test:8443/x].each do |url|
        expect { stack.get(url) }.to raise_error(described_class::UnsafeHost), url
      end
    end
  end
end
