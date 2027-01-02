# frozen_string_literal: true

require 'rails_helper'

# A steward adds a price to a product and takes one off sale; a price is never edited.
RSpec.describe BetterTogether::Billing::PricesController do
  include_context 'with entitlement fixtures'
  include_context 'with billing switched on'

  let(:locale) { :en }
  let(:product) { create(:better_together_billing_product) }

  def prices_path = better_together.billing_product_prices_path(product, locale:)

  it 'turns a member away from choosing the primary price' do
    price = create(:better_together_billing_price, product:)
    sign_in buyer_user
    patch better_together.make_primary_billing_product_price_path(product, price, locale:)

    expect(price.reload).not_to be_primary
  end

  it 'turns a member away' do
    sign_in buyer_user

    expect do
      post prices_path, params: { billing_price: { amount: '5', currency: 'USD' } }
    end.not_to(change(BetterTogether::Billing::Price, :count))
  end

  context 'when signed in as a steward' do
    before { sign_in steward_user }

    it 'shows the form with the note that a price never changes' do
      get better_together.new_billing_product_price_path(product, locale:)

      expect(response.body).to include('billing-price-form', 'billing-price-immutable-note')
    end

    it 'limits the price form to the enabled currencies, starting with the default' do
      host_platform.update!(billing_currency_settings: { 'enabled' => %w[CAD EUR], 'primary' => 'EUR' })

      get better_together.new_billing_product_price_path(product, locale:)

      expect(response.body).to include('<option selected="selected" value="EUR">')
      expect(response.body).to include('value="CAD"')
      expect(response.body).not_to include('value="USD"')
    end

    it 'refuses a price in a currency that is not enabled' do
      host_platform.update!(billing_currency_settings: { 'enabled' => %w[CAD], 'primary' => 'CAD' })

      expect do
        post better_together.billing_product_prices_path(product, locale:), params: { billing_price: { amount: '5.00', currency: 'USD' } }
      end.not_to change(BetterTogether::Billing::Price, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'adds a price from an amount typed in major units', :aggregate_failures do
      post prices_path, params: { billing_price: { amount: '7.50', currency: 'USD', label_en: 'Early bird' } }

      price = product.prices.sole
      expect(price).to have_attributes(amount_cents: 750, currency: 'USD', platform_id: host_platform.id, label: 'Early bird')
      expect(response).to redirect_to_billing_screen(better_together.billing_product_path(product, locale:))
    end

    it 'refuses an amount that is not a number, and shows the error' do
      post prices_path, params: { billing_price: { amount: 'lots', currency: 'USD' } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(product.prices).to be_empty
    end

    it 'takes a price off sale, keeping it' do
      price = create(:better_together_billing_price, product:)
      patch better_together.archive_billing_product_price_path(product, price, locale:)

      expect(price.reload).to be_archived
      expect(product.current_price).to be_nil
    end

    describe 'choosing the primary price' do
      let!(:monthly) { create(:better_together_billing_price, product:, kind: 'recurring', interval: 'month', created_at: 1.day.ago) }
      let!(:yearly) { create(:better_together_billing_price, product:, kind: 'recurring', interval: 'year', amount_cents: 5000) }

      it 'makes the price primary, so a buyer is offered it, and says so', :aggregate_failures do
        patch better_together.make_primary_billing_product_price_path(product, yearly, locale:)

        expect(response).to redirect_to_billing_screen(better_together.billing_product_path(product, locale:))
        expect(yearly.reload).to be_primary
        expect(product.reload.current_price).to eq(yearly)
      end

      it 'takes the mark from the price that had it' do
        monthly.make_primary!
        patch better_together.make_primary_billing_product_price_path(product, yearly, locale:)

        expect([monthly.reload.primary?, yearly.reload.primary?]).to eq([false, true])
      end

      it 'refuses a price that is off sale' do
        yearly.archive!
        patch better_together.make_primary_billing_product_price_path(product, yearly, locale:)

        expect(yearly.reload).not_to be_primary
      end

      it 'returns to the plan page for a plan' do
        plan = create(:better_together_billing_plan, platform: host_platform)
        price = plan.current_price
        patch better_together.make_primary_billing_product_price_path(plan, price, locale:)

        expect(response).to redirect_to_billing_screen(better_together.billing_plan_path(plan, locale:))
      end

      it 'cannot reach a price of another platform\'s product' do
        other = create(:better_together_billing_product, platform: create(:better_together_platform))
        foreign = create(:better_together_billing_price, product: other)
        patch better_together.make_primary_billing_product_price_path(other, foreign, locale:)

        expect(response).to have_http_status(:not_found)
        expect(foreign.reload).not_to be_primary
      end
    end

    it 'cannot add a price to another platform\'s product' do
      other = create(:better_together_billing_product, platform: create(:better_together_platform))

      post better_together.billing_product_prices_path(other, locale:), params: { billing_price: { amount: '5', currency: 'USD' } }

      expect(response).to have_http_status(:not_found)
    end
  end
end
