# frozen_string_literal: true

require 'rails_helper'

# What still uses a currency is found from the records themselves, not from the list of currencies currently on sale.
RSpec.describe BetterTogether::Billing::Currencies::Update, '.call' do # rubocop:disable RSpec/SpecFilePathFormat
  include_context 'with subscription fixtures'
  include_context 'with billing switched on'

  def update(enabled:, primary:) = described_class.call(platform: host_platform, enabled:, primary:)

  before { allow(BetterTogether::Billing::Configuration).to receive(:default_currency).and_return(nil) }

  it 'refuses to drop the currency of a live subscription whose price was archived when the plan was sold in another currency' do
    start_subscription
    old = sub_plan.current_price
    host_platform.billing_prices.update_all(active: false, archived_at: Time.current) # rubocop:disable Rails/SkipsModelValidations
    create(:better_together_billing_price, product: sub_plan, kind: 'recurring', interval: old.interval, interval_count: 1,
                                           currency: 'CAD', amount_cents: 4000)

    result = update(enabled: %w[CAD], primary: 'CAD')

    expect(result.errors).to eq([[:in_use_subscriptions, 'USD']])
    expect(host_platform.reload.billing_currency_settings).to eq({})
  end

  it 'refuses to drop the currency of an order still waiting for payment' do
    place_order(purpose: 'subscription', payment_method: 'cash', line_items: [{ purchasable: sub_plan }])
    create(:better_together_billing_price, product: create(:better_together_billing_product, platform: host_platform),
                                           platform: host_platform, currency: 'CAD')

    expect(update(enabled: %w[CAD], primary: 'CAD').errors).to include([:in_use_orders, 'USD'])
  end
end
