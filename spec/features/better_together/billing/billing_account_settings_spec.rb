# frozen_string_literal: true

require 'rails_helper'

# In a real browser: a buyer filters their order history, makes another saved address the default, and turns billing
# emails off and on again. Each screen also passes axe.
RSpec.describe 'Billing account settings', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include BetterTogether::BillingAddressHelpers

  include_context 'with subscription fixtures'
  include_context 'with billing switched on'

  let(:locale) { I18n.default_locale }
  let(:wcag) { %i[wcag2a wcag2aa wcag21a wcag21aa] }
  let!(:buyer_user) { find_or_create_test_user('user@example.test') }
  let(:buyer) { buyer_user.person }
  let!(:term) { start_subscription }
  let(:order) { term.periods.first.order }

  before do
    Current.platform = host_platform
    capybara_login_as_user
  end

  after { Current.platform = nil }

  it 'filters the order history by year and clears the filter', :aggregate_failures do
    order.update_columns(created_at: Time.utc(2025, 6, 1)) # rubocop:disable Rails/SkipsModelValidations
    visit "/#{locale}/billing/orders"
    expect(page).to have_css('#billing-orders-filters', wait: 10)
    expect(page).to be_axe_clean.within('main').according_to(*wcag).skipping('region')

    select '2025', from: 'billing-orders-filter-year'
    click_button 'billing-orders-filter-btn'
    expect(page).to have_current_path(/year=2025/, wait: 10)
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(order)}")

    select 'Cancelled', from: 'billing-orders-filter-status'
    click_button 'billing-orders-filter-btn'
    expect(page).to have_css('#billing-orders-empty', wait: 10)
    click_link 'billing-orders-filter-clear'
    expect(page).to have_no_css('#billing-orders-filter-clear', wait: 10)
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(order)}")
  end

  it 'makes another address the default', :aggregate_failures do
    create_billing_address_for(buyer, settlement_name: 'Corner Brook')
    second = create_billing_address_for(buyer, settlement_name: 'Stephenville')
    visit "/#{locale}/billing/billing_addresses"
    expect(page).to have_css('#billing-addresses-list', wait: 10)
    expect(page).to be_axe_clean.within('main').according_to(*wcag).skipping('region')

    find("##{ActionView::RecordIdentifier.dom_id(second, :make_default)}").click
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(second, :default_badge)}", wait: 10)
  end

  it 'turns billing emails off and on again', :aggregate_failures do
    visit "/#{locale}/billing/notification_preferences"
    expect(page).to have_css('#billing-notification-preferences-form', wait: 10)
    expect(page).to be_axe_clean.within('main').according_to(*wcag).skipping('region')

    find('#billing-notify-email').click
    click_button 'billing-notification-preferences-btn'
    expect(page).to have_css('.alert', text: 'saved', wait: 10)
    expect(page).to have_no_css('#billing-notify-email:checked')
    expect(buyer.reload.notification_preferences['notify_billing_by_email']).to be(false)

    find('#billing-notify-email').click
    click_button 'billing-notification-preferences-btn'
    page.document.synchronize(10) { raise Capybara::ExpectationNotMet, 'not saved yet' unless buyer.reload.notification_preferences['notify_billing_by_email'] }
    expect(page).to have_css('#billing-notify-email:checked', wait: 10)
  end
end
