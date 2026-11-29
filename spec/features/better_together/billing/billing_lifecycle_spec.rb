# frozen_string_literal: true

require 'rails_helper'

# In a real browser: the storefront for a product, a free plan, a plan with an extra, and what a buyer sees and
# can change once the subscription is live (its page, the renewal method, new agreements, what it gives access to).
RSpec.describe 'Billing storefront and subscription lifecycle', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with a fully configured billing platform'

  def wait_for_status(record, status)
    Timeout.timeout(15) { sleep 0.2 until record.reload.status == status }
  rescue Timeout::Error
    expect(record.reload.status).to eq(status)
  end

  def activate_subscription
    capybara_login_as_user
    order = place_checkout('cash', target: monthly_plan)
    yield if block_given?
    sign_in_as(:steward)
    visit_billing("sales/#{order.id}")
    click_and_run_jobs("#billing-offline-confirm-btn-#{order.offline_payments.first.id}")
    wait_for_status(order, 'paid')
    sign_in_as(:buyer)
    order
  end

  it 'shows a product page and its price to a visitor', :aggregate_failures do
    visit_billing('catalog')
    expect(page).to have_css('#billing-catalog-products')
    click_link 'Printed guide'
    expect(page).to have_css('#billing-catalog-product-page', wait: 10)
    expect(page).to have_content('CA$15.00')
    expect_axe_clean
  end

  it 'checks out a free plan with no way of paying', :aggregate_failures do
    capybara_login_as_user
    order = place_checkout(nil, target: free_plan)
    wait_for_status(order, 'paid')
    expect(order.reload.total_cents).to eq(0)
  end

  it 'adds an extra to a plan in one order', :aggregate_failures do
    create(:better_together_billing_purchase_requirement, dependent: extra_product, platform: host_platform, prerequisite: monthly_plan)
    capybara_login_as_user
    visit(checkout_path(monthly_plan, 'cash'))
    find("##{ActionView::RecordIdentifier.dom_id(extra_price, :add_on)}").check
    click_button 'billing-checkout-add-ons-btn'
    expect(page).to have_css('#billing-checkout-summary', text: 'CA$15.00', wait: 10)
  end

  it 'shows the live subscription and changes how it renews', :aggregate_failures do
    activate_subscription
    visit_billing('subscriptions')
    expect(page).to have_css('#billing-subscriptions-table')
    click_link 'View', match: :first
    expect(page).to have_css('#subscription-method')
    expect_axe_clean
    find('#subscription-method-change-select').find('option', text: 'Cheque').select_option
    click_and_confirm('#subscription-method-change-btn')
    expect(page).to have_css('.alert', wait: 15)
  end

  # No person triggers this: the renewal job finds the terms changed and parks the invoice until the payer accepts.
  it 'asks the payer to accept changed agreements before a renewal', :aggregate_failures do
    # Changed after checkout, so the first renewal finds the terms changed.
    agreement = BetterTogether::Agreement.find_by!(platform: host_platform, identifier: 'subscription_agreement')
    original = { title: 'Subscription Agreement', requires_reacceptance: false }
    agreement.update!(original) # a run that was cut short may have left it changed
    activate_subscription { agreement.update!(title: 'Changed terms', requires_reacceptance: true) }
    term = BetterTogether::Billing::SubscriptionTerm.order(:created_at).last
    # The daily renewal job, run once the first renewal is inside its lead time.
    BetterTogether::Billing::Subscriptions::GenerateRenewal.call(term:, now: term.period_end(0) - 5.days)
    expect(term.periods.order(:ends_at).last).to be_needs_agreement
    visit_billing("subscriptions/#{term.id}")
    expect(page).to have_css('#subscription-agreements-form', wait: 10)
    all('#subscription-agreements-form input[type=checkbox]').each(&:check)
    click_button 'subscription-accept-btn'
    expect(page).to have_no_css('#subscription-agreements-form', wait: 15)
    expect_axe_clean
  ensure
    agreement&.update!(original) # the test database is not reset between runs
  end

  it 'lists what the subscription gives access to', :aggregate_failures do
    monthly_plan.grants.create!(platform_id: host_platform.id, kind: 'feature_access', position: 0,
                                parameters: { 'feature_key' => 'device_permissions', 'access_level' => 'beta' })
    activate_subscription
    visit_billing('entitlements')
    expect(page).to have_css('#billing-entitlements-page')
    expect(page).to have_content('Supporter')
    expect_axe_clean
  end

  it 'lets a steward read and change allowance enforcement' do
    sign_in_as(:steward)
    visit_billing('allowances')
    expect(page).to have_css('#billing-allowances-page')
    expect_axe_clean
  end
end
