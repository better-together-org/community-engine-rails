# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::OidcSigningKeyPolicy do
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:record) { BetterTogether::OidcSigningKey.new(platform:) }
  let(:manager) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:member) { find_or_create_test_user('user@example.test', 'SecureTest123!@#', :user) }

  before { configure_host_platform }

  it "lets the platform's manager see and rotate keys" do
    policy = described_class.new(manager, record)

    expect([policy.index?, policy.rotate?]).to eq([true, true])
  end

  it 'refuses a signed-in person without platform management, and anonymous visitors' do
    [member, nil].each do |user|
      policy = described_class.new(user, record)

      expect([policy.index?, policy.rotate?]).to eq([false, false])
    end
  end

  it 'refuses a manager of a different platform' do
    other = BetterTogether::OidcSigningKey.new(platform: create(:better_together_platform))

    expect(described_class.new(manager, other).rotate?).to be(false)
  end
end
