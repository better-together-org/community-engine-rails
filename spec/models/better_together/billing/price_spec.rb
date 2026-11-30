# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Billing::Price do
  include_context 'with billing switched on'

  let!(:host_platform) { configure_host_platform }
  let(:product) { create(:better_together_billing_product, name: 'Storage top-up') }

  it 'has a valid factory and takes its platform from the product' do
    price = create(:better_together_billing_price, product:)

    expect(price.platform_id).to eq(product.platform_id)
  end

  it 'is in one of the platform\'s enabled currencies once a steward has chosen them, and in any until then' do
    expect(build(:better_together_billing_price, product:, currency: 'GBP')).to be_valid

    product.platform.update!(billing_currency_settings: { 'enabled' => %w[CAD], 'primary' => 'CAD' })

    expect(build(:better_together_billing_price, product:, currency: 'GBP')).not_to be_valid
    expect(build(:better_together_billing_price, product:, currency: 'CAD')).to be_valid
  end

  it 'is a registered purchasable' do
    expect(BetterTogether::Billing::Purchasable.model_names).to include('BetterTogether::Billing::Price')
  end

  it 'refuses a price on another platform from its product' do
    other = create(:better_together_platform)
    price = build(:better_together_billing_price, product:, platform: other)

    expect(price).not_to be_valid
  end

  it 'describes itself with the product name and the label' do
    price = create(:better_together_billing_price, product:, label: 'Early bird')

    expect(price.purchasable_description).to eq('Storage top-up - Early bird')
  end

  it 'takes its tax category from the product' do
    category = create(:better_together_billing_tax_category, platform: host_platform)
    product.update!(tax_category: category)

    expect(create(:better_together_billing_price, product:).purchasable_tax_category).to eq(category)
  end

  it 'cannot change its amount or currency once made' do
    price = create(:better_together_billing_price, product:, amount_cents: 500)

    expect(price.update(amount_cents: 900)).to be(false)
  end

  it 'is no longer purchasable once archived, or when its product is off' do
    price = create(:better_together_billing_price, product:)
    expect(price).to be_purchasable

    price.archive!
    expect(price).not_to be_purchasable
    expect(price).to be_archived

    other = create(:better_together_billing_price, product:)
    product.update!(active: false)
    expect(other.reload).not_to be_purchasable
  end

  it 'is fulfilled through its order, never renews, and is not an extra or a plan line' do
    price = create(:better_together_billing_price, product:)

    expect([price.fulfilled_by_order?, price.renews?, price.extra?, price.plan_line?]).to eq([true, false, false, false])
  end

  describe 'recurring prices' do
    it 'is one time unless it says otherwise, with no interval' do
      price = create(:better_together_billing_price, product:)

      expect(price).to have_attributes(kind: 'one_time', interval: nil, interval_count: 1, billing_interval: 'one_time')
      expect(price).not_to be_recurring
    end

    it 'recurs every interval_count intervals and reports its interval' do
      price = create(:better_together_billing_price, product:, kind: 'recurring', interval: 'month', interval_count: 3)

      expect(price).to be_recurring
      expect(price.billing_interval).to eq('month')
    end

    it 'starts a subscription and is read as a plan line, and is not given through its order' do
      price = create(:better_together_billing_price, product:, kind: 'recurring', interval: 'month')

      expect([price.renews?, price.plan_line?, price.fulfilled_by_order?, price.extra?]).to eq([true, true, false, false])
    end

    it 'refuses a recurring price with no interval, an unknown interval, or a one-time price with one' do
      expect(build(:better_together_billing_price, product:, kind: 'recurring')).not_to be_valid
      expect(build(:better_together_billing_price, product:, kind: 'recurring', interval: 'fortnight')).not_to be_valid
      expect(build(:better_together_billing_price, product:, interval: 'month')).not_to be_valid
    end

    it 'cannot change its kind or interval once made' do
      price = create(:better_together_billing_price, product:, kind: 'recurring', interval: 'month')

      expect(price.update(interval: 'year')).to be(false)
      expect(price.update(kind: 'one_time', interval: nil)).to be(false)
    end

    it 'keeps a lookup key unique on its platform, and any number may have none' do
      create(:better_together_billing_price, product:, lookup_key: 'storage-5gb')

      expect(build(:better_together_billing_price, product:, lookup_key: 'storage-5gb')).not_to be_valid
      expect(build(:better_together_billing_price, product:, lookup_key: nil)).to be_valid
    end
  end

  describe 'primary' do
    it 'is not primary until a steward chooses it' do
      expect(create(:better_together_billing_price, product:)).not_to be_primary
    end

    it 'is one per product and kind: choosing another takes it from the last' do
      first = create(:better_together_billing_price, product:)
      second = create(:better_together_billing_price, product:)
      first.make_primary!
      second.make_primary!

      expect([first.reload.primary?, second.reload.primary?]).to eq([false, true])
    end

    it 'is kept apart per kind, so a recurring and a one-time price can each be primary' do
      once = create(:better_together_billing_price, product:)
      monthly = create(:better_together_billing_price, product:, kind: 'recurring', interval: 'month')
      once.make_primary!
      monthly.make_primary!

      expect([once.reload.primary?, monthly.reload.primary?]).to eq([true, true])
    end

    it 'is refused twice for one product and kind, by the model and by the database index' do
      create(:better_together_billing_price, product:, primary: true)
      other = build(:better_together_billing_price, product:, primary: true)

      expect(other).not_to be_valid
      expect { other.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it 'cannot be set on a price that is off sale' do
      price = create(:better_together_billing_price, product:)
      price.archive!

      expect(price.update(primary: true)).to be(false)
      expect(price.errors[:primary]).to be_present
    end

    it 'is cleared when the price is archived or deactivated' do
      archived = create(:better_together_billing_price, product:, primary: true)
      archived.archive!
      expect(archived.reload).not_to be_primary

      other_product = create(:better_together_billing_product)
      deactivated = create(:better_together_billing_price, product: other_product, primary: true)
      deactivated.update!(active: false)
      expect(deactivated.reload).not_to be_primary
    end
  end
end
