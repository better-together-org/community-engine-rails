# frozen_string_literal: true

require 'rails_helper'

# In a real browser: a buyer reads when a season ends and has no cancel button (7.10), a yearly term shows its renewal day, and
# the steward sees the end or renewal in the subscribers list and detail (7.16).
RSpec.describe 'Billing fixed-date renewal and subscribers', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with subscription fixtures'
  include_context 'with billing switched on'

  let(:locale) { I18n.default_locale }
  let!(:buyer_user) { find_or_create_test_user('user@example.test') }
  let(:buyer) { buyer_user.person }
  let(:plan) do
    create(:better_together_billing_plan, processor: nil, processor_price_id: nil, processor_product_id: nil, amount_cents: 3000,
                                          currency: 'USD', accepted_payment_methods: %w[cash], listed: true)
  end
  let!(:season) do
    create(:better_together_billing_price, product: plan, platform: host_platform, currency: 'USD', term_end_kind: 'fixed_date',
                                           term_starts_on: Time.zone.today - 30, term_ends_on: Time.zone.today + 60, term_repeats: false,
                                           amount_cents: 9200)
  end
  let!(:yearly) do
    create(:better_together_billing_price, product: plan, platform: host_platform, currency: 'USD', term_end_kind: 'fixed_date',
                                           term_ends_on: Time.zone.today + 150, term_repeats: true, amount_cents: 36_500)
  end
  let(:wcag) { %i[wcag2a wcag2aa wcag21a wcag21aa] }

  before { Current.platform = host_platform }

  after { Current.platform = nil }

  def buy(price)
    order = place_order(buyer:, purpose: 'subscription', payment_method: 'cash', line_items: [{ purchasable: price }])
    pay_manually(order)
    follow_up
    order.reload.subject
  end

  def switch_user
    Capybara.reset_session!
    page.driver.browser.manage.delete_all_cookies
    @capybara_signed_in_user_email = nil
  end

  it 'shows a season end date with neither cancel nor resume, then the steward sees it too', :aggregate_failures do
    term = buy(season)

    capybara_login_as_user
    visit "/#{locale}/billing/subscriptions/#{term.id}"
    expect(page).to have_css('#subscription-term-ends')
    expect(page).to have_no_css('#subscription-cancel-btn')
    expect(page).to have_no_css('#subscription-resume-btn')
    expect(page).to be_axe_clean.within('main').according_to(*wcag).skipping('region')

    switch_user
    capybara_login_as_platform_manager
    visit "/#{locale}/billing/subscribers"
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(term, :index_term_kind)}", text: 'Season')
    visit "/#{locale}/billing/subscribers/#{term.id}"
    expect(page).to have_css('#subscriber-term-ends')
    expect(page).to have_no_css('#subscriber-resume-btn')
  end

  it 'shows the renewal day of a yearly term, with cancel still offered', :aggregate_failures do
    term = buy(yearly)

    capybara_login_as_user
    visit "/#{locale}/billing/subscriptions/#{term.id}"
    expect(page).to have_css('#subscription-term-renews', text: 'Renews every year')
    expect(page).to have_css('#subscription-cancel-btn')
    expect(page).to be_axe_clean.within('main').according_to(*wcag).skipping('region')
  end
end
