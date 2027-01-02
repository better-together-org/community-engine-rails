# frozen_string_literal: true

require 'rails_helper'

# In a real browser, as the steward: the sales list and a sale, returning what was paid toward a sale that will not
# complete, a walk-up sale for a member and for someone off the platform, and deciding a buyer's refund request.
RSpec.describe 'Billing sales, walk-up sales and refund requests', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with a fully configured billing platform'

  def wait_for_status(record, status)
    Timeout.timeout(15) { sleep 0.2 until record.reload.status == status }
  rescue Timeout::Error
    expect(record.reload.status).to eq(status)
  end

  def paid_order
    order = place_order(buyer:, purpose: 'subscription', payment_method: 'cash', tax_address: { country_iso: 'CA', region_code: 'NL' },
                        line_items: [{ purchasable: monthly_plan }])
    BetterTogether::Billing::OfflinePayments::Transition.receive(order.offline_payments.first, by: steward)
    order.reload
  end

  def ask_for_refund(order)
    order.refund_requests.create!(requester: buyer, reason: 'requested_by_buyer', amount_cents: 500, currency: 'CAD',
                                  details: 'I only used it for a week')
  end

  def pick_member(name)
    find('#billing-walk-up-form .ss-main', match: :first).click
    find('.ss-content .ss-search input').set(name.first(5))
    find('.ss-content .ss-option', text: name, wait: 10).click
  end

  it 'lists sales and opens one', :aggregate_failures do
    order = paid_order
    sign_in_as(:steward)
    visit_billing('sales')
    expect(page).to have_css('#billing-sales-table')
    expect_axe_clean
    find("##{ActionView::RecordIdentifier.dom_id(order)} a", text: 'View').click
    expect(page).to have_current_path(%r{/billing/sales/#{order.id}}, wait: 10)
    expect_axe_clean
  end

  it 'returns the store credit paid toward a sale that will not complete', :aggregate_failures do
    # The buyer's own add-a-payment click is driven in billing_credit_purchases_spec.
    give_buyer_credit(5000)
    order = place_order(buyer:, purpose: 'subscription', payment_method: 'cash', tax_address: { country_iso: 'CA', region_code: 'NL' },
                        line_items: [{ purchasable: monthly_plan }])
    BetterTogether::Billing::Orders::AddPayment.call(order:, payment_method: 'store_credit', amount_cents: 300, idempotency_key: 'sales-spec')
    sign_in_as(:steward)
    visit_billing("sales/#{order.id}")
    expect(page).to have_css('#billing-sale-return-parts')
    click_button 'billing-sale-return-credit-btn'
    expect(page).to have_css('.alert', wait: 15)
    credit_payment = order.payments.find_by!(processor: 'store_credit')
    expect(credit_payment.reload.refunded_cents).to eq(300)
    expect(credit_payment.refundable_cents).to eq(0)
  end

  it 'records a walk-up sale for a member', :aggregate_failures do
    sign_in_as(:steward)
    visit_billing('walk_up_sale/new')
    pick_member(buyer.name)
    fill_in 'billing-walk-up-buyer-email', with: buyer.email
    find('#billing-walk-up-plan').find("option[value='#{monthly_plan.id}']").select_option
    select 'Cash', from: 'billing-walk-up-method'
    check 'billing-walk-up-agreements'
    check 'billing-walk-up-received'
    click_button 'billing-walk-up-submit'
    expect(page).to have_no_css('#billing-walk-up-form', wait: 15), -> { page.all('#billing-walk-up-error, .alert').map(&:text).join }
    expect(BetterTogether::Billing::Order.order(:created_at).last.buyer).to eq(buyer)
  end

  it 'records a walk-up sale for someone who is not on the platform', :aggregate_failures do
    sign_in_as(:steward)
    visit_billing('walk_up_sale/new')
    find('#billing-walk-up-plan').find("option[value='#{monthly_plan.id}']").select_option
    select 'Cash', from: 'billing-walk-up-method'
    fill_in 'billing-walk-up-buyer-name', with: 'Odalys Fortier'
    fill_in 'billing-walk-up-buyer-email', with: 'odalys@example.test'
    fill_in 'billing-walk-up-address-line1', with: '1 Water St'
    fill_in 'billing-walk-up-address-city-name', with: "St. John's"
    fill_in 'billing-walk-up-address-country-name', with: 'Canada'
    check 'billing-walk-up-agreements'
    click_button 'billing-walk-up-submit'
    expect(page).to have_no_css('#billing-walk-up-form', wait: 15)
    expect(BetterTogether::Billing::Order.order(:created_at).last.buyer_email).to eq('odalys@example.test')
  end

  it 'approves a refund request', :aggregate_failures do
    request = ask_for_refund(paid_order)
    sign_in_as(:steward)
    visit_billing('refund_requests')
    expect(page).to have_css('#billing-refund-requests-table')
    expect_axe_clean
    visit_billing("refund_requests/#{request.id}")
    fill_in 'billing-refund-decision-note', with: 'Approved, sorry it was not for you'
    click_button 'billing-refund-approve-btn'
    wait_for_status(request, 'approved')
    expect(request.reload.status).to eq('approved')
    expect(request.approved_amount_cents).to eq(500)
    expect(request.order.payments.sum(&:refunded_cents)).to eq(500)
  end

  it 'declines a refund request with a note', :aggregate_failures do
    request = ask_for_refund(paid_order)
    sign_in_as(:steward)
    visit_billing("refund_requests/#{request.id}")
    fill_in 'billing-refund-decision-note', with: 'The period was used'
    click_button 'billing-refund-decline-btn'
    wait_for_status(request, 'declined')
    expect(request.reload.decision_note).to eq('The period was used')
  end
end
