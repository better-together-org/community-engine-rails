# frozen_string_literal: true

require 'rails_helper'

# After the money is in: receipts and tax, refunds, and cancelling what was never paid.
RSpec.describe 'Billing e2e: orders, receipts and refunds', :js, :no_auth, :skip_host_setup, retry: 0, type: :feature do # rubocop:disable RSpec/DescribeClass
  include_context 'with a billing e2e world'

  # rubocop:disable-next Metrics/AbcSize -- one step as a person does it
  def read_and_tick_refund_policy
    return unless page.has_css?('#billing-refund-policy-accept', visible: :all, wait: 2)

    find('#billing-refund-policy-view').click
    expect(page).to have_css('#agreementModal.show #agreement_modal_frame', wait: 10)
    page.execute_script(<<~JS)
      const body = document.getElementById('agreement_modal_frame').closest('.modal-body');
      body.scrollTop = body.scrollHeight;
      body.dispatchEvent(new Event('scroll', { bubbles: true }));
    JS
    expect(page).to have_css("#billing-refund-policy-accept[data-better-together-agreement-enabled='true']", visible: :all, wait: 10)
    sleep 0.5
    find('#agreementModal .modal-footer [data-bs-dismiss="modal"]').click
    expect(page).to have_no_css('#agreementModal.show', wait: 10)
    find('#billing-refund-policy-accept').click
  end

  # rubocop:disable-next Metrics/AbcSize -- one step as a person does it
  def ask_for_refund(order)
    visit order[:path]
    click_link I18n.t('better_together.billing.refund_requests.ask_link')
    expect(page).to have_css('#billing-refund-request-form', wait: 20)
    select(find('#billing-refund-request-reason').all('option').last.text, from: 'billing-refund-request-reason')
    fill_in 'billing-refund-request-amount', with: '5.00'
    fill_in 'billing-refund-request-details', with: 'E2E: asking for part back'
    read_and_tick_refund_policy
    click_button 'billing-refund-request-submit'
    expect(page).to have_css('#billing-order-refund-requests', wait: 20)
  end

  def decide_refund(order, button, note)
    visit_billing('refund_requests')
    find('#billing-refund-requests-table tr', text: order[:number]).find("a[href*='/billing/refund_requests/']", match: :first).click
    fill_in 'billing-refund-decision-note', with: note
    with_jobs do
      click_and_confirm_if_asked("##{button}")
      expect_notice
    end
  end

  { 'approves' => %w[billing-refund-approve-btn 5.00], 'declines' => ['billing-refund-decline-btn', nil] }.each do |verb, (button, amount)|
    it "lets a member ask for a refund that the steward #{verb}", :aggregate_failures, story: %w[4.7 4.8 4.9] do
      member = buyer_account
      order = pay_by_cash(member, cash_plan)
      sign_in_to_target(member)
      ask_for_refund(order)

      note = unique('decision')
      sign_in_to_target(steward_account)
      decide_refund(order, button, note)

      sign_in_to_target(member)
      eventually_shows(order[:path], note, within: '#billing-order-refund-requests')
      expect(page).to have_css('main', text: amount) if amount
    end
  end

  it 'shows tax on the order, and gives invoice and receipt as PDFs, again in French and by email',
     :aggregate_failures, story: %w[2.9 1.15 4.2] do
    member = buyer_account
    order = pay_by_cash(member, cash_plan)
    sign_in_to_target(member)
    eventually_shows(order[:path], 'Paid', within: '.billing-order-status-badge')
    expect(page).to have_css('main', text: /(HST|GST|QST) \(\d/)
    eventually_shows(order[:path], '', within: '.billing-order-receipt-download')

    expect(fetch_download('.billing-order-invoice-download')).to eq([200, '%PDF'])
    expect(fetch_download('.billing-order-receipt-download')).to eq([200, '%PDF'])
    with_jobs do
      find('#billing-order-resend-receipt-btn').click
      expect_notice
    end
    visit "/fr#{order[:path].delete_prefix("/#{billing_locale}")}"
    with_jobs do
      find("[id^='regenerate_documents_submit']", match: :first).click
      expect_notice
    end
  end

  it 'filters the order history by year and status', :aggregate_failures, story: %w[4.2] do
    member = buyer_account
    sign_in_to_target(member)
    order = buy_plan(cash_plan, 'cash')

    visit_billing('orders')
    select Date.current.year.to_s, from: 'billing-orders-filter-year'
    click_button 'billing-orders-filter-btn'
    expect(page).to have_current_path(/year=/, wait: 20)
    expect(page).to have_css('main', text: order[:number])
    select 'Cancelled', from: 'billing-orders-filter-status'
    click_button 'billing-orders-filter-btn'
    expect(page).to have_current_path(/status=cancelled/, wait: 20)
    expect(page).to have_no_css('main', text: order[:number])
    click_link 'billing-orders-filter-clear'
    expect(page).to have_css('main', text: order[:number])
  end

  it 'lets the buyer cancel an unpaid order', story: %w[4.4] do
    sign_in_to_target(buyer_account)
    order = buy_plan(cash_plan, 'cash')

    click_and_confirm('#billing-order-cancel-btn')
    eventually_shows(order[:path], 'Cancelled', within: '.billing-order-status-badge')
    expect(page).to have_css('.billing-order-status-badge', text: 'Cancelled')
  end

  it 'lets the steward cancel an unpaid order, and mark a cheque bounced', :aggregate_failures, story: %w[2.12] do
    member = buyer_account
    sign_in_to_target(member)
    cancelled = buy_plan(cash_plan, 'cash')
    sign_in_to_target(member)
    bounced = buy_plan(other_plan, 'cheque')

    sign_in_to_target(steward_account)
    open_sale(cancelled[:number])
    click_and_confirm('#billing-sale-cancel-btn')
    expect_notice
    open_sale(bounced[:number])
    sale = URI.parse(current_url).path
    settle_with("[id^='billing-offline-confirm-btn']")
    visit sale
    settle_with("[id^='billing-offline-bounce-btn']")

    sign_in_to_target(member)
    eventually_shows(cancelled[:path], 'Cancelled', within: '.billing-order-status-badge')
    visit bounced[:path]
    expect(page).to have_no_css('.billing-order-status-badge', text: /\APaid\z/)
  end
end
