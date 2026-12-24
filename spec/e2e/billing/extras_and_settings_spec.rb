# frozen_string_literal: true

require 'rails_helper'

# Extras that need a plan, saving a payment method again, and store credit from a steward or a promotion code.
RSpec.describe 'Billing e2e: extras, settings and credit', :js, :no_auth, :skip_host_setup, retry: 0, type: :feature do # rubocop:disable RSpec/DescribeClass
  include_context 'with a billing e2e world'

  def open_extra
    visit_billing('catalog')
    within('#billing-catalog-products') { click_link extra_name, match: :first }
    expect(page).to have_css('#billing-catalog-product-page', wait: 20)
  end

  it 'tells a member without a plan what an extra needs instead of offering it', story: %w[1.10] do
    sign_in_to_target(buyer_account)
    open_extra

    expect(page).to have_css('.billing-locked-reason', text: 'Needs')
    expect(page).to have_no_css('#billing-catalog-product-page a.btn-primary')
  end

  it 'sells the extra along with the plan, on one order', story: %w[1.10 2.11] do
    sign_in_to_target(buyer_account)
    order = buy_plan(cash_plan, 'cash', add_on: extra_name)

    visit order[:path]
    expect(page).to have_css('main', text: extra_name)
    expect(page).to have_css('main', text: cash_plan)
  end

  it 'saves a payment method that is already set up', story: %w[2.12] do
    sign_in_to_target(steward_account)
    visit_billing('processor_settings')
    find('#billing-processor-edit-cash').click
    find('#billing-processor-setting-save-btn').click

    expect(page).to have_css('.alert-success, .alert-info, .alert-notice', wait: 20)
    expect(page).to have_no_css('.alert-danger')
  end

  it 'lets a member redeem a promotion code once, and refuses a made-up one', :aggregate_failures, story: %w[4.11] do
    sign_in_to_target(steward_account)
    visit_billing('promotions/new')
    fill_in 'billing-promotion-name', with: "E2E #{SecureRandom.hex(3)}"
    fill_in 'billing-promotion-amount', with: '2.00'
    fill_in 'billing-promotion-max', with: '1'
    click_button 'billing-promotion-save-btn'
    code = find('#billing-promotion-code-display', wait: 20).text.strip

    sign_in_to_target(buyer_account)
    visit_billing('credit')
    fill_in 'billing-promotion-code', with: 'NOPE-NOPE-NOPE-NOPE'
    click_button 'billing-promotion-redeem-btn'
    expect(page).to have_text('That code is not valid.')
    fill_in 'billing-promotion-code', with: code
    click_button 'billing-promotion-redeem-btn'
    expect(page).to have_css("[id^='usable_']", text: '2.00', wait: 20)
  end

  it 'shows a member the store credit a steward grants them', story: %w[4.11] do
    buyer = buyer_account
    sign_in_to_target(steward_account)
    visit_billing('credit_accounts')
    find('#billing-credit-lookup-form .ss-main', wait: 20).click
    find('.ss-content .ss-search input').set(buyer.name)
    find('.ss-content .ss-option', text: buyer.name, match: :first, wait: 20).click
    click_button 'billing-credit-lookup-btn'
    expect(page).to have_css('#billing-credit-grant-form', wait: 20)
    fill_in 'billing-credit-grant-amount', with: '3.00'
    fill_in 'billing-credit-grant-note', with: 'E2E grant'
    click_and_confirm_if_asked('#billing-credit-grant-btn')
    expect(page).to have_css('.alert', text: /\S/, wait: 20)

    sign_in_to_target(buyer)
    visit_billing('credit')
    expect(page).to have_css("[id^='usable_']", text: '3.00', wait: 20)
  end
end
