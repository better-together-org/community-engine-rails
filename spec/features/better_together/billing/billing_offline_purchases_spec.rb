# frozen_string_literal: true

require 'rails_helper'

# In a real browser, for each way of paying outside the platform: the buyer places the order and sees how to pay,
# the steward settles it (or does not), and the buyer sees the result. Also both ways of cancelling and the hold.
RSpec.describe 'Billing offline purchases', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with a fully configured billing platform'

  # The browser acts on its own thread; poll until the record shows the result.
  def wait_for_status(record, status)
    Timeout.timeout(15) { sleep 0.2 until record.reload.status == status }
  rescue Timeout::Error
    expect(record.reload.status).to eq(status)
  end

  def offline_for(order) = order.offline_payments.first

  def place_as_buyer(method)
    capybara_login_as_user
    place_checkout(method, target: monthly_plan)
  end

  def open_sale_as_steward(order)
    sign_in_as(:steward)
    visit_billing("sales/#{order.id}")
  end

  def expect_buyer_sees(order, text)
    sign_in_as(:buyer)
    visit_billing("orders/#{order.id}")
    expect(page).to have_content(text)
  end

  describe 'cash' do
    it 'shows the buyer how to pay, then a steward marks it received and the subscription starts', :aggregate_failures do
      order = place_as_buyer('cash')
      expect(page).to have_content('At the hall')
      expect(page).to have_css('#billing-order-agreements')
      expect_axe_clean
      open_sale_as_steward(order)
      click_and_run_jobs("#billing-offline-confirm-btn-#{offline_for(order).id}")
      wait_for_status(order, 'paid')
      expect_buyer_sees(order, 'Paid')
      visit_billing('subscriptions')
      expect(page).to have_content('Supporter')
    end
  end

  describe 'cheque' do
    it 'is received, then cleared' do
      order = place_as_buyer('cheque')
      expect(page).to have_content('Alex Seller')
      open_sale_as_steward(order)
      click_and_confirm("#billing-offline-confirm-btn-#{offline_for(order).id}")
      wait_for_status(offline_for(order), 'received')
      visit_billing("sales/#{order.id}")
      expect(page).to have_css("#billing-offline-clear-btn-#{offline_for(order).id}", wait: 15)
      click_and_run_jobs("#billing-offline-clear-btn-#{offline_for(order).id}")
      wait_for_status(order, 'paid')
    end

    it 'is received, then bounced, and the order stays unpaid' do
      order = place_as_buyer('cheque')
      open_sale_as_steward(order)
      click_and_confirm("#billing-offline-confirm-btn-#{offline_for(order).id}")
      wait_for_status(offline_for(order), 'received')
      visit_billing("sales/#{order.id}")
      expect(page).to have_css("#billing-offline-bounce-btn-#{offline_for(order).id}", wait: 15)
      click_and_confirm("#billing-offline-bounce-btn-#{offline_for(order).id}")
      expect(page).to have_css('.alert', wait: 15)
      wait_for_status(offline_for(order), 'bounced')
      expect(order.reload.status).not_to eq('paid')
    end
  end

  describe 'e-Transfer' do
    it 'is claimed by the buyer, then received by the steward', :aggregate_failures do
      order = place_as_buyer('etransfer')
      expect(page).to have_content('alex@example.test')
      fill_in "billing-offline-claim-reference-#{offline_for(order).id}", with: 'REF-4471'
      click_button "billing-offline-claim-btn-#{offline_for(order).id}"
      expect(page).to have_css("#billing-offline-claimed-note-#{offline_for(order).id}", wait: 10)
      open_sale_as_steward(order)
      expect(page).to have_content('REF-4471')
      click_and_run_jobs("#billing-offline-confirm-btn-#{offline_for(order).id}")
      wait_for_status(order, 'paid')
    end

    it 'is rejected with a reason the buyer then reads' do
      order = place_as_buyer('etransfer')
      open_sale_as_steward(order)
      fill_in "reject_reason_#{offline_for(order).id}", with: 'Nothing arrived from that address'
      click_and_confirm("#billing-offline-reject-btn-#{offline_for(order).id}")
      expect(page).to have_css('.alert', wait: 15)
      expect_buyer_sees(order, 'Nothing arrived from that address')
    end

    it 'can be cancelled by the steward after the buyer said it was sent' do
      order = place_as_buyer('etransfer')
      fill_in "billing-offline-claim-reference-#{offline_for(order).id}", with: 'REF-4472'
      click_button "billing-offline-claim-btn-#{offline_for(order).id}"
      # Wait for the claim to land before the session is swapped, or the in-flight request races the sign-in.
      expect(page).to have_css("#billing-offline-claimed-note-#{offline_for(order).id}", wait: 10)
      open_sale_as_steward(order)
      click_and_confirm('#billing-sale-cancel-btn')
      wait_for_status(order, 'cancelled')
      expect(order.reload.status).to eq('cancelled')
    end
  end

  describe 'cancelling an unpaid order' do
    it 'lets the buyer cancel it' do
      order = place_as_buyer('cash')
      click_and_confirm('#billing-order-cancel-btn')
      wait_for_status(order, 'cancelled')
      expect(order.reload.status).to eq('cancelled')
    end

    it 'lets a steward cancel it' do
      order = place_as_buyer('cash')
      open_sale_as_steward(order)
      click_and_confirm('#billing-sale-cancel-btn')
      wait_for_status(order, 'cancelled')
      expect(order.reload.status).to eq('cancelled')
    end
  end

  describe 'the hold on cash' do
    it 'lapses when nobody confirms it in time, and the buyer is told' do
      order = place_as_buyer('cash')
      order.update_columns(expires_at: 1.hour.ago) # rubocop:disable Rails/SkipsModelValidations
      offline_for(order).update_columns(expires_at: 1.hour.ago) # rubocop:disable Rails/SkipsModelValidations
      perform_enqueued_jobs { BetterTogether::Billing::ExpireOfflinePaymentsJob.perform_now }
      expect(order.reload.status).to eq('expired')
      expect_buyer_sees(order, 'Expired')
    end
  end

  it 'queues what waits for a steward' do
    order = place_as_buyer('cash')
    sign_in_as(:steward)
    visit_billing('offline_payments')
    expect(page).to have_css("#billing-offline-queue ##{ActionView::RecordIdentifier.dom_id(offline_for(order))}")
  end

  it 'fits a phone: checkout result, the buyer order and the steward sale', :aggregate_failures do
    order = place_as_buyer('etransfer')
    page.driver.browser.manage.window.resize_to(390, 844)
    [billing_path("orders/#{order.id}"), billing_path('offline_payments')].each do |path|
      visit path
      expect(page).to have_css('main', wait: 10)
      expect_fits_viewport
    end
    sign_in_as(:steward)
    visit_billing("sales/#{order.id}")
    expect_fits_viewport
    expect_axe_clean
  ensure
    page.driver.browser.manage.window.resize_to(1400, 1400)
  end
end
