# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Oidc::SigningKeyMaintenanceJob do
  let(:platform) do
    create(:better_together_platform).tap { |record| record.update!(identity_provider_enabled: true) }
  end

  it 'rotates an aged key and retires a long-superseded one' do
    aged = create(:better_together_oidc_signing_key, platform:, activated_at: 91.days.ago)
    stale = create(:better_together_oidc_signing_key, :retiring, platform:, superseded_at: 8.days.ago)

    described_class.perform_now

    expect(aged.reload).to be_retiring
    expect(stale.reload).to be_retired
    expect(BetterTogether::OidcSigningKey.current_for!(platform)).not_to eq(aged)
  end

  it "carries on past one platform's failing key" do
    create(:better_together_oidc_signing_key, platform:, activated_at: 91.days.ago)
    stale = create(:better_together_oidc_signing_key, :retiring, platform:, superseded_at: 8.days.ago)
    allow(BetterTogether::OidcSigningKey).to receive(:rotate!).and_raise('boom')

    expect { described_class.perform_now }.not_to raise_error
    expect(stale.reload).to be_retired
  end

  it 'leaves a young key alone' do
    key = create(:better_together_oidc_signing_key, platform:)

    described_class.perform_now

    expect(key.reload).to be_active
  end
end
