# frozen_string_literal: true

require 'rails_helper'

# The guard that decides where the browser suite in spec/e2e may go.
RSpec.describe BetterTogether::E2E::Target do
  subject(:live) { described_class.new(url: 'https://test.communityengine.app/', accounts_file: path, env: {}) }

  let(:path) { Rails.root.join("tmp/e2e_accounts_#{SecureRandom.hex(4)}.json").to_s }
  let(:accounts) do
    { steward: { email: 'steward@bettertogethersolutions.com', password: 'p1' },
      buyers: [{ email: 'buyer@bettertogethersolutions.com', password: 'p2', name: 'Buyer One' }] }
  end

  before { File.write(path, accounts.to_json) }
  after { FileUtils.rm_f(path) }

  it 'is the local app when no URL is given' do
    expect(described_class.current({})).to be_local
  end

  it 'reads a listed app, its names and its accounts', :aggregate_failures do
    expect(live).not_to be_local
    expect(live.url).to eq('https://test.communityengine.app')
    expect(live.catalog(:cash_plan)).to be_present
    expect(live.steward.email).to eq('steward@bettertogethersolutions.com')
  end

  it 'hands out each buyer once', :aggregate_failures do
    expect(live.next_buyer.name).to eq('Buyer One')
    expect { live.next_buyer }.to raise_error(described_class::Refused, /no unused buyer/)
  end

  it 'does not hand the same buyer to the next example, which has its own target' do
    live.next_buyer
    again = described_class.new(url: 'https://test.communityengine.app', accounts_file: path, env: {})

    expect { again.next_buyer }.to raise_error(described_class::Refused, /no unused buyer/)
  end

  it 'gives each parallel worker its own buyers' do
    second = described_class.new(url: 'https://test.communityengine.app', accounts_file: path,
                                 env: { 'PARALLEL_TEST_GROUPS' => '2', 'TEST_ENV_NUMBER' => '2' })

    expect { second.next_buyer }.to raise_error(described_class::Refused, /no unused buyer/)
  end

  it 'refuses a host that is not listed' do
    expect { described_class.new(url: 'https://communityengine.app', accounts_file: path) }
      .to raise_error(described_class::Refused, /not listed/)
  end

  it 'refuses plain http' do
    expect { described_class.new(url: 'http://test.communityengine.app', accounts_file: path) }
      .to raise_error(described_class::Refused, /https/)
  end

  it 'refuses to run without an accounts file' do
    expect { described_class.new(url: 'https://test.communityengine.app') }
      .to raise_error(described_class::Refused, /E2E_ACCOUNTS_FILE/)
  end

  context 'with an account in someone else’s mail domain' do
    let(:accounts) do
      { steward: { email: 'steward@bettertogethersolutions.com', password: 'p1' },
        buyers: [{ email: 'someone@example.org', password: 'p2' }] }
    end

    it 'refuses, so no mail goes to a stranger' do
      expect { live }.to raise_error(described_class::Refused, /email domains/)
    end
  end
end
