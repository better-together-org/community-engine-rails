# frozen_string_literal: true

require 'rails_helper'

# In a real browser: a steward makes a price that ends on a date (stories 7.1, 7.2), a visitor reads when it ends and what
# joining today costs (7.3), and a buyer sees the same at checkout (7.4, 7.6).
RSpec.describe 'Billing fixed-date terms', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with subscription fixtures'
  include_context 'with billing switched on'

  let(:locale) { I18n.default_locale }
  let!(:buyer_user) { find_or_create_test_user('user@example.test') }
  let(:plan) do
    create(:better_together_billing_plan, processor: nil, processor_price_id: nil, processor_product_id: nil, amount_cents: 3000,
                                          currency: 'USD', accepted_payment_methods: %w[cash], listed: true, name: 'Garden membership')
  end
  let(:wcag) { %i[wcag2a wcag2aa wcag21a wcag21aa] }

  before do
    Current.platform = host_platform
    host_platform.update!(feature_gate_rollouts: { 'billing_fixed_date_terms' => 'stable' })
  end

  after { Current.platform = nil }

  it 'lets a steward make a yearly price that ends on a date, and refuses a past date', :aggregate_failures do
    capybara_login_as_platform_manager
    visit "/#{locale}/billing/products/#{plan.id}/prices/new"
    expect(page).to be_axe_clean.within('main').according_to(*wcag).skipping('region')

    fill_in 'billing-price-amount', with: '365'
    select 'On a date', from: 'price-term-end-kind'
    fill_in 'price-term-ends-on', with: Time.zone.today - 3
    check 'price-term-repeats'
    click_button 'billing-price-submit'
    expect(page).to have_text('needs your attention', wait: 10)
    expect(plan.prices.where(term_end_kind: 'fixed_date')).to be_empty

    fill_in 'price-term-ends-on', with: Time.zone.today + 200
    check 'price-term-repeats' unless find('#price-term-repeats').checked?
    click_button 'billing-price-submit'
    Timeout.timeout(15) { sleep 0.2 until plan.prices.exists?(term_end_kind: 'fixed_date') }
    expect(plan.prices.find_by(term_end_kind: 'fixed_date')).to be_repeating_fixed_date
  end

  it 'tells a visitor and then a buyer when the term ends and what joining costs', :aggregate_failures do
    price = create(:better_together_billing_price, product: plan, platform: host_platform, currency: 'USD', term_end_kind: 'fixed_date',
                                                   term_starts_on: Time.zone.today - 60, term_ends_on: Time.zone.today + 90,
                                                   term_repeats: false, amount_cents: 9200)

    visit "/#{locale}/billing/catalog/#{plan.id}"
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(price, :term_note)}", text: 'Ends on')
    expect(page).to be_axe_clean.within('main').according_to(*wcag).skipping('region')

    capybara_login_as_user
    visit "/#{locale}/billing/checkout/new?price_id=#{price.id}"
    expect(page).to have_css('#checkout-term-note', text: 'From today')
    expect(page).to have_css('#checkout-first-term-amount')
    expect(page).to be_axe_clean.within('main').according_to(*wcag).skipping('region')
  end

  it 'does not offer a season that has ended', :aggregate_failures do
    price = create(:better_together_billing_price, product: plan, platform: host_platform, currency: 'USD', term_end_kind: 'fixed_date',
                                                   term_starts_on: Time.zone.today - 30, term_ends_on: Time.zone.today + 1, term_repeats: false,
                                                   amount_cents: 9200)
    travel_to(Time.zone.today + 3) do
      capybara_login_as_user
      visit "/#{locale}/billing/checkout/new?price_id=#{price.id}"
      expect(page).to have_no_css('#checkout-term-note')
    end
  end
end
