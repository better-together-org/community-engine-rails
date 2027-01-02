# frozen_string_literal: true

require 'rails_helper'

# The member's own billing area: finding it, their subscription and its renewal, addresses, emails and credit.
RSpec.describe 'Billing e2e: the member account', :js, :no_auth, :skip_host_setup, retry: 0, type: :feature do # rubocop:disable RSpec/DescribeClass
  include_context 'with a billing e2e world'

  def subscribed_member
    member = buyer_account
    order = pay_by_cash(member, cash_plan)
    sign_in_to_target(member)
    eventually_shows(order[:path], 'Paid', within: '.billing-order-status-badge')
    member
  end

  it 'finds Billing from the menu, with the plan, renewal and access on it', :aggregate_failures, story: %w[4.1 4.3] do
    subscribed_member
    visit "/#{billing_locale}"
    expect(page).to have_css("nav a[href$='/billing']", visible: :all)
    visit_billing
    expect(page).to have_css('#billing-hub-page', text: cash_plan)
    open_first_subscription
    expect(page).to have_css('#subscription-through', text: /\d{4}/)
    expect(page).to have_css('main', text: cash_plan)
    visit_billing('entitlements')
    expect(page).to have_css('#billing-entitlements-page')
  end

  it 'changes how renewals are paid', story: %w[4.6] do
    subscribed_member
    open_first_subscription
    find('#subscription-method-change-select').find('option', text: 'Cheque').select_option
    click_and_confirm_if_asked('#subscription-method-change-btn')

    expect_notice
  end

  it 'switches a monthly subscription to yearly from the next period', :aggregate_failures, story: %w[4.5] do
    subscribed_member
    open_first_subscription
    yearly = find('#subscription-plan-change-select').all('option').map(&:text).find { |text| text.include?('a year') }
    expect(yearly).to be_present, "#{cash_plan} needs a yearly price for this check"
    select yearly, from: 'subscription-plan-change-select'
    click_and_confirm_if_asked('#subscription-plan-change-btn')
    expect(page).to have_css('#subscription-plan-change-pending', text: 'a year', wait: 20)
    click_and_confirm_if_asked('#subscription-plan-change-withdraw-btn')
    expect(page).to have_no_css('#subscription-plan-change-pending', wait: 20)
  end

  it 'keeps the billing address typed at checkout, on the addresses page', :aggregate_failures do
    sign_in_to_target(buyer_account)
    buy_plan(cash_plan, 'cash')
    visit_billing('billing_addresses')

    expect(page).to have_css('#billing-addresses-list [id*="address"]', minimum: 1)
  end

  it 'turns billing emails off and on again', story: %w[4.11 4.1] do
    sign_in_to_target(buyer_account)
    visit_billing('notification_preferences')
    was_checked = find('#billing-notify-email').checked?
    2.times do
      find('#billing-notify-email').click
      click_button 'billing-notification-preferences-btn'
      expect_notice
    end

    expect(find('#billing-notify-email').checked?).to eq(was_checked)
  end

  it 'pays in full with store credit and keeps the rest', :aggregate_failures, story: %w[4.11] do
    member = buyer_account
    sign_in_to_target(steward_account)
    grant_credit_to(member, '50.00')
    sign_in_to_target(member)
    order = buy_plan(cash_plan, 'store_credit')

    eventually_shows(order[:path], 'Paid', within: '.billing-order-status-badge')
    visit_billing('credit')
    expect(page).to have_css("[id^='usable_']", text: /\d/)
    expect(page).to have_no_css("[id^='usable_']", text: '50.00')
  end

  it 'splits an order between two ways of paying, and adds a payment afterwards', :aggregate_failures, story: %w[2.12] do
    sign_in_to_target(buyer_account)
    order = buy_plan(cash_plan, 'cash', parts: { cheque: '4.00' })
    expect(page).to have_css('main', text: 'Cheque')

    visit order[:path]
    find('#billing-order-add-payment-method').find('option', text: 'e-Transfer').select_option
    fill_in 'billing-order-add-payment-amount', with: '1.00'
    click_button 'billing-order-add-payment-btn'
    expect_notice
  end
end
