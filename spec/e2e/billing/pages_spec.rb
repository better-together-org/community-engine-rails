# frozen_string_literal: true

require 'rails_helper'

# Every billing page loads for who may see it, fits a phone, and shows a visitor nothing private.
RSpec.describe 'Billing e2e: pages', :js, :no_auth, :skip_host_setup, retry: 0, type: :feature do # rubocop:disable RSpec/DescribeClass
  include_context 'with a billing e2e world'

  def member_pages = [nil, 'catalog', 'subscriptions', 'orders', 'entitlements']
  def steward_pages = %w[plans products sales refund_requests offline_payments walk_up_sale/new]
  def private_marks = '#billing-hub-page, #billing-walk-up-form, #billing-products-table, #billing-plans-table'

  it 'shows a signed-out visitor nothing private', :aggregate_failures, story: %w[safety P12] do
    Capybara.reset_session!
    (member_pages - ['catalog'] + steward_pages).each do |tail|
      visit_billing(tail)
      expect(page).to have_no_css(private_marks), "#{billing_path(tail)} showed private content"
    end
  end

  it 'loads every member page on a desktop and a phone', :aggregate_failures, story: %w[4.1 4.2 4.3 4.11] do
    sign_in_to_target(buyer_account)
    member_pages.each { |tail| expect_page_loads(billing_path(tail)) }
    page.current_window.resize_to(390, 844)
    member_pages.each do |tail|
      expect_page_loads(billing_path(tail))
      expect_fits_viewport
    end
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  it 'loads every steward page, and each product page', :aggregate_failures, story: %w[4.8] do
    sign_in_to_target(steward_account)
    steward_pages.each { |tail| expect_page_loads(billing_path(tail)) }
    visit_billing('products')
    links = all("#billing-products-table a[href*='/billing/products/']").map { |link| link[:href] }
    links.reject { |href| href.end_with?('/edit') }.uniq.each { |href| expect_page_loads(href) }
  end

  it 'shows the billing pages in Spanish, French and Ukrainian with nothing untranslated', :aggregate_failures, story: %w[locales] do
    { buyer_account => member_pages, steward_account => steward_pages }.each do |account, tails|
      sign_in_to_target(account)
      %w[es fr uk].product(tails).each do |locale, tail|
        expect_page_loads("/#{locale}#{billing_path(tail).delete_prefix("/#{billing_locale}")}")
        expect(page).to have_no_css('.translation_missing')
        expect(page).to have_no_text(/translation missing/i)
      end
    end
  end
end
