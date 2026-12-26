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
      allow(Resolv).to receive(:getaddresses).and_return(['169.254.169.254'])

      expect(described_class.public_host?('issuer.internal.test')).to be(false)
    end
  end
end
