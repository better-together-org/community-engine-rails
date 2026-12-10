# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Billing::Currencies::Update do
  let(:platform) { create(:better_together_platform) }

  def update(enabled:, primary:) = described_class.call(platform:, enabled:, primary:)

  it 'saves the currencies in use and the default, upper case and sorted' do
    result = update(enabled: %w[usd cad], primary: 'cad')

    expect(result).to be_success
    expect(platform.reload.billing_currency_settings).to eq('enabled' => %w[CAD USD], 'primary' => 'CAD')
  end

  it 'refuses an empty choice, an unknown code and a default that is not in use' do
    expect(update(enabled: [], primary: 'USD').errors).to include([:none_enabled])
    expect(update(enabled: %w[USD ZZZ], primary: 'USD').errors).to include([:unknown, 'ZZZ'])
    expect(update(enabled: %w[USD], primary: 'CAD').errors).to include([:primary_not_enabled])
    expect(platform.reload.billing_currency_settings).to eq({})
  end

  describe 'dropping a currency that is still in use' do
    before { platform.update!(billing_currency_settings: { 'enabled' => %w[CAD USD], 'primary' => 'CAD' }) }

    it 'is refused while a price is on sale in it' do
      create(:better_together_billing_price, platform:, currency: 'USD', product: create(:better_together_billing_product, platform:))

      expect(update(enabled: %w[CAD], primary: 'CAD').errors).to eq([[:in_use_prices, 'USD']])
    end

    it 'is refused while someone holds credit in it' do
      account = BetterTogether::Billing::Credit.account_for(platform:, holder: create(:better_together_person), currency: 'USD')
      account.update_columns(balance_cents: 500) # rubocop:disable Rails/SkipsModelValidations

      expect(update(enabled: %w[CAD], primary: 'CAD').errors).to eq([[:in_use_credit, 'USD']])
    end

    it 'is allowed once nothing uses it' do
      expect(update(enabled: %w[CAD], primary: 'CAD')).to be_success
    end
  end
end
