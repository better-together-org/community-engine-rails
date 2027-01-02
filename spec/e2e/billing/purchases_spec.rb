# frozen_string_literal: true

require 'rails_helper'

# A member buys, a steward settles, and the member sees the result: each way of paying outside the platform,
# a rejected payment, and a free plan.
RSpec.describe 'Billing e2e: purchases', :js, :no_auth, :skip_host_setup, retry: 0, type: :feature do # rubocop:disable RSpec/DescribeClass
  include_context 'with a billing e2e world'

  %w[cash etransfer cheque].each do |method|
    it "takes a plan paid by #{method} through to a subscription and a receipt", :aggregate_failures, story: %w[2.11 2.12 1.2] do
      buyer = buyer_account
      sign_in_to_target(buyer)
      order = buy_plan(cash_plan, method)
      claim_sent_payment if method == 'etransfer'

      sign_in_to_target(steward_account)
      confirm_payment(order[:number], method)

      sign_in_to_target(buyer)
      eventually_shows(order[:path], 'Paid', within: '.billing-order-status-badge')
      expect(page).to have_link('Download receipt')
      open_first_subscription
      expect(page).to have_css('main', text: cash_plan)
    end
  end

  it 'cancels the order when the steward rejects the payment, and tells the buyer why', story: %w[2.12] do
    buyer = buyer_account
    sign_in_to_target(buyer)
    order = buy_plan(cash_plan, 'etransfer')

    sign_in_to_target(steward_account)
    open_sale(order[:number])
    find("[id^='reject_reason_']").set('E2E: nothing arrived')
    click_and_confirm("[id^='billing-offline-reject-btn']")
    expect(page).to have_css('.alert', wait: 20)

    sign_in_to_target(buyer)
    eventually_shows(order[:path], 'E2E: nothing arrived')
  end

  it 'gives a free plan without asking how to pay', story: %w[0.5 3.1] do
    sign_in_to_target(buyer_account)
    open_checkout_for(free_plan_name)
    choose_billing_address(state: 'Newfoundland')
    order = place_the_order

    expect(order[:number]).to be_present
  end

  it 'lets a subscriber cancel at period end and keep it after all, and ask for another plan', :aggregate_failures, story: %w[4.4 4.5] do
    buyer = buyer_account
    sign_in_to_target(buyer)
    order = buy_plan(cash_plan, 'cash')
    sign_in_to_target(steward_account)
    confirm_payment(order[:number], 'cash')

    sign_in_to_target(buyer)
    eventually_shows(order[:path], 'Paid', within: '.billing-order-status-badge')
    open_first_subscription
    click_and_confirm('#subscription-cancel-btn')
    expect(page).to have_css('#subscription-resume-btn', wait: 20)
    click_and_confirm_if_asked('#subscription-resume-btn')
    expect(page).to have_css('#subscription-cancel-btn', wait: 20)

    click_and_confirm_if_asked('#subscription-plan-change-btn')
    expect(page).to have_css('#subscription-plan-change-pending', wait: 20)
    click_and_confirm('#subscription-plan-change-withdraw-btn')
    expect(page).to have_no_css('#subscription-plan-change-pending', wait: 20)
  end
end
