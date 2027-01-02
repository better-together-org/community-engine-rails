# frozen_string_literal: true

require 'rails_helper'

# In a real browser: a steward finds a member and grants store credit, the buyer sees it and pays an order with it,
# and an order can be paid part by one way and the rest by another, at checkout or afterwards.
RSpec.describe 'Billing credit and part payments', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with a fully configured billing platform'

  def wait_for_status(record, status)
    Timeout.timeout(15) { sleep 0.2 until record.reload.status == status }
  rescue Timeout::Error
    expect(record.reload.status).to eq(status)
  end

  def grant_in_browser(amount) # rubocop:disable Metrics/AbcSize
    sign_in_as(:steward)
    visit_billing('credit_accounts')
    expect(page).to have_css('#billing-credit-lookup-person', visible: :all, wait: 10)
    expect(page).to have_css('#billing-credit-lookup-form .ss-main', wait: 5)
    find('#billing-credit-lookup-form .ss-main').click
    find('.ss-content .ss-search input').set(buyer.name.first(4))
    find('.ss-content .ss-option', text: buyer.name, wait: 10).click
    click_button 'billing-credit-lookup-btn'
    expect(page).to have_css('#billing-credit-grant-form', wait: 10)
    fill_in 'billing-credit-grant-amount', with: amount
    find('#billing-credit-grant-currency').find('option[value="CAD"]').select_option
    fill_in 'billing-credit-grant-note', with: 'Welcome credit'
    click_and_confirm('#billing-credit-grant-btn')
  end

  it 'lets a steward grant credit that the buyer then sees', :aggregate_failures do
    grant_in_browser('50.00')
    expect(page).to have_css('.alert', wait: 15)
    sign_in_as(:buyer)
    visit_billing('credit')
    expect(page).to have_css('#billing-credit-page')
    expect(page).to have_content('CA$50.00')
    expect_axe_clean
  end

  it 'pays an order in full with store credit', :aggregate_failures do
    give_buyer_credit(5000)
    capybara_login_as_user
    order = place_checkout('store_credit', target: monthly_plan)
    wait_for_status(order, 'paid')
    expect(order.reload.status).to eq('paid')
    visit_billing('credit')
    expect(page).to have_content('CA$38.50')
  end

  it 'offers store credit only when it covers the order', :aggregate_failures do
    capybara_login_as_user
    visit(checkout_path(monthly_plan, nil))
    choose_billing_address
    expect(page).to have_css('#billing-checkout-method-cash', wait: 10)
    expect(page).to have_no_css('#billing-checkout-method-store_credit')

    sign_in_as(:steward)
    visit(checkout_path(monthly_plan, nil))
    choose_billing_address
    expect(page).to have_content('You do not have enough store credit for this.', wait: 10)
  end

  it 'splits an order across two ways of paying at checkout', :aggregate_failures do
    capybara_login_as_user
    order = place_checkout('cash', target: monthly_plan, parts: { cheque: '4.00' })
    expect(order.offline_payments.pluck(:processor)).to contain_exactly('cash', 'cheque')
    expect(order.payments.sum(:amount_cents)).to eq(1150)
  end

  it 'adds a payment to an unpaid order afterwards', :aggregate_failures do
    capybara_login_as_user
    order = place_checkout('cash', target: monthly_plan)
    expect(page).to have_css('#billing-order-add-payment')
    find('#billing-order-add-payment-method').find('option', text: 'Cheque').select_option
    fill_in 'billing-order-add-payment-amount', with: '3.00'
    click_button 'billing-order-add-payment-btn'
    Timeout.timeout(15) { sleep 0.2 until order.reload.payments.count == 2 }
    expect(order.payments.count).to eq(2)
  end
end
