# frozen_string_literal: true

require 'rails_helper'

# The screens for a term that ends on a calendar date: the price form, catalog, checkout, subscription and subscriber pages.
RSpec.describe 'Fixed-date term screens' do # rubocop:disable RSpec/DescribeClass
  include_context 'with subscription fixtures'
  include_context 'with billing switched on'

  let(:locale) { :en }
  let(:plan) do
    create(:better_together_billing_plan, processor: nil, processor_price_id: nil, processor_product_id: nil, billing_interval: 'month',
                                          amount_cents: 3000, currency: 'USD', accepted_payment_methods: %w[cash store_credit],
                                          grace_days: 7, listed: true)
  end
  let(:season) { make_price(term_ends_on: Date.new(2027, 8, 31), term_starts_on: Date.new(2027, 6, 1), term_repeats: false, amount_cents: 9200) }
  let(:yearly) { make_price(term_ends_on: Date.new(2027, 8, 31), term_repeats: true, amount_cents: 36_500) }

  def make_price(**attrs)
    travel_to(Time.utc(2027, 1, 15)) do
      create(:better_together_billing_price, product: plan, platform: host_platform, currency: 'USD', term_end_kind: 'fixed_date', **attrs)
    end
  end

  def gate(level) = host_platform.update!(feature_gate_rollouts: { 'billing_fixed_date_terms' => level })

  describe 'the price form' do
    before { sign_in steward_user }

    it 'offers the date fields once the feature is on' do
      gate('stable')

      get better_together.new_billing_product_price_path(plan, locale:)

      expect(response.body).to include('price-term-end-kind', 'price-term-ends-on', 'price-term-starts-on', 'price-term-repeats',
                                       'price-short-first-term', 'price-min-days-left')
    end

    it 'leaves the date fields out while the feature is off' do
      gate('off')

      get better_together.new_billing_product_price_path(plan, locale:)

      expect(response.body).not_to include('price-term-end-kind')
    end

    it 'ignores date fields sent while the feature is off' do
      gate('off')

      post better_together.billing_product_prices_path(plan, locale:),
           params: { billing_price: { amount: '40', currency: 'USD', term_end_kind: 'fixed_date', term_ends_on: '2099-08-31' } }

      expect(plan.prices.order(:created_at).last).not_to be_fixed_date
    end

    it 'saves a price that ends on a date when the feature is on' do
      gate('stable')

      post better_together.billing_product_prices_path(plan, locale:),
           params: { billing_price: { amount: '365', currency: 'USD', term_end_kind: 'fixed_date', term_ends_on: (Time.zone.today + 200).to_s,
                                      term_repeats: '1', short_first_term: 'full' } }

      expect(plan.prices.order(:created_at).last).to be_repeating_fixed_date
    end
  end

  describe 'the catalog and checkout' do
    before do
      season
      yearly
      travel_to(Time.utc(2027, 7, 2, 15))
    end

    it 'says when a season ends and what joining today costs' do
      get better_together.billing_catalog_plan_path(plan, locale:)

      expect_html_contents('Ends on August 31, 2027', 'From today: US$61.00')
      expect(response.body).to include(ActionView::RecordIdentifier.dom_id(season, :term_note))
    end

    it 'says which day a yearly term renews' do
      get better_together.billing_catalog_plan_path(plan, locale:)

      expect_html_content('Renews every year on August 31')
    end

    it 'shows the first-term amount and a note at checkout' do
      sign_in buyer_user
      get better_together.new_billing_checkout_path(price_id: season.id, locale:)

      expect(response.body).to include('checkout-term-note', 'checkout-first-term-amount')
      expect_html_content('US$61.00')
    end

    context 'with a late purchase that can roll into the next term' do
      let!(:rolling) do
        make_price(term_ends_on: Date.new(2027, 8, 31), term_repeats: true, amount_cents: 36_500, short_first_term: 'rollover_full',
                   min_days_left: 92)
      end

      before { sign_in buyer_user }

      it 'offers the roll-over at checkout, taken by default, with both end dates and amounts' do
        travel_to(Time.utc(2027, 7, 2, 15)) do
          get better_together.new_billing_checkout_path(price_id: rolling.id, locale:)
        end

        expect(response.body).to include('checkout-rollover-choice', 'checkout-rollover-yes', 'checkout-rollover-no')
        expect_html_contents('August 31, 2028: US$365.00', 'August 31, 2027: US$61.00')
        expect(response.body).to match(/checkout-rollover-yes[^>]*checked/)
      end

      it 'reloads the whole page on a roll-over choice, so every checkout form carries it' do
        travel_to(Time.utc(2027, 7, 2, 15)) do
          get better_together.new_billing_checkout_path(price_id: rolling.id, locale:)
        end

        expect(response.body).to match(/<form[^>]*id="billing-checkout-rollover-form"[^>]*data-turbo-frame="_top"/)
      end

      it 'shows the short term when the buyer declines' do
        travel_to(Time.utc(2027, 7, 2, 15)) do
          get better_together.new_billing_checkout_path(price_id: rolling.id, rollover: '0', locale:)
        end

        expect(response.body).to match(/checkout-rollover-no[^>]*checked/)
        expect(response.body).to include('id="checkout-first-term-amount">US$61.00')
      end

      it 'offers nothing early in the term' do
        travel_to(Time.utc(2027, 3, 3)) do
          get better_together.new_billing_checkout_path(price_id: rolling.id, locale:)
        end

        expect(response.body).not_to include('checkout-rollover-choice')
      end
    end

    it 'shows nothing extra for a plain price' do
      plain = create(:better_together_billing_plan, listed: true)
      get better_together.billing_catalog_plan_path(plain, locale:)

      expect(response.body).not_to include('term-note')
    end
  end

  describe 'the subscription pages' do
    let(:order) do
      travel_to(Time.utc(2027, 7, 2, 15)) do
        placed = place_order(purpose: 'subscription', payment_method: 'cash', line_items: [{ purchasable: season }])
        pay_manually(placed)
        follow_up
        placed.reload
      end
    end
    let(:term) { order.subject }

    before do
      season
      travel_to(Time.utc(2027, 7, 10))
    end

    it 'shows when a season ends and offers neither cancel nor resume' do
      sign_in buyer_user
      get better_together.billing_subscription_path(term, locale:)

      expect(response.body).to include('subscription-term-ends')
      expect(response.body).not_to include('subscription-cancel-btn', 'subscription-resume-btn')
    end

    it 'shows the end to a steward on the subscriber page, with no resume' do
      sign_in steward_user
      get better_together.billing_subscriber_path(term, locale:)

      expect(response.body).to include('subscriber-term-ends')
      expect(response.body).not_to include('subscriber-resume-btn')
    end
  end
end
