# frozen_string_literal: true

require 'rails_helper'

# The steward's back office: products, walk-up sales, promotions and reports.
RSpec.describe 'Billing e2e: steward back office', :js, :no_auth, :skip_host_setup, retry: 0, type: :feature do # rubocop:disable RSpec/DescribeClass
  include_context 'with a billing e2e world'

  def open_walk_up_for(email:, name: nil)
    visit_billing('walk_up_sale/new')
    if name
      find('#billing-walk-up-plan', wait: 20)
      fill_in 'billing-walk-up-buyer-name', with: name
      fill_in 'billing-walk-up-address-line1', with: '1 Water St'
      fill_in 'billing-walk-up-address-city-name', with: "St. John's"
      fill_in 'billing-walk-up-address-country-name', with: 'Canada'
    end
    fill_in 'billing-walk-up-buyer-email', with: email
    find('#billing-walk-up-plan').find('option', text: cash_plan, match: :first).select_option
    select 'Cash', from: 'billing-walk-up-method'
    check 'billing-walk-up-agreements'
  end

  def record_the_sale
    with_jobs do
      click_button 'billing-walk-up-submit'
      expect(page).to have_no_css('#billing-walk-up-form', wait: 30)
    end
  end

  it 'records a walk-up sale for a member and for someone without an account', :aggregate_failures, story: %w[4.8 2.12] do
    member = buyer_account
    sign_in_to_target(steward_account)
    open_walk_up_for(email: member.email)
    find('#billing-walk-up-form .ss-main', match: :first).click
    find('.ss-content .ss-search input').set(member.name)
    find('.ss-content .ss-option', text: member.name, match: :first, wait: 20).click
    check 'billing-walk-up-received'
    record_the_sale

    visitor_email = "e2e-walkup-#{SecureRandom.hex(3)}@#{member.email.split('@').last}"
    visitor = unique('visitor')
    open_walk_up_for(name: visitor, email: visitor_email)
    record_the_sale
    visit_billing('sales')
    expect(page).to have_css('#billing-sales-table', text: visitor)
  end

  it 'creates products that are used up or run for a term, and what one grants', :aggregate_failures, story: %w[1.10 0.1] do
    sign_in_to_target(steward_account)
    names = { 'until-used' => unique('pack'), 'fixed-term' => unique('pass') }
    names.each do |lifetime, name|
      visit_billing('products/new')
      fill_in 'billing_product[identifier]', with: name.parameterize
      find('[id$="-name_en"]', match: :first).set(name)
      choose "billing-product-lifetime-#{lifetime}"
      if lifetime == 'fixed-term'
        fill_in 'billing-product-term-length', with: '3'
        select 'month', from: 'billing-product-term-unit'
      end
      uncheck 'billing_product_listed'
      click_button 'billing-product-submit'
      expect_notice
    end

    product = open_record('products', names['fixed-term'])
    click_and_confirm_if_asked('#billing-grant-feature-btn')
    expect_notice
    visit product
    expect(page).to have_css("[id^='grants_list'] li", count: 1, wait: 20)
    click_and_confirm_if_asked("[id^='grants_list'] li [id^='remove_btn']")
    expect_notice
    visit product
    expect(page).to have_no_css("[id^='grants_list'] li", wait: 20)
  end

  it 'switches a promotion off and on', story: %w[4.11] do
    sign_in_to_target(steward_account)
    name = unique('promotion')
    visit_billing('promotions/new')
    fill_in 'billing-promotion-name', with: name
    fill_in 'billing-promotion-amount', with: '1.00'
    fill_in 'billing-promotion-max', with: '1'
    click_button 'billing-promotion-save-btn'
    expect(page).to have_css('#billing-promotion-code-display', wait: 20)

    %w[deactivate activate deactivate].each do |step|
      visit_billing('promotions')
      find('tr', text: name).find("[id^='#{step}_btn']").click
      expect_notice
    end
  end

  it 'returns the store credit paid toward a sale that will not complete', :aggregate_failures, story: %w[2.12 4.11] do
    member = buyer_account
    sign_in_to_target(steward_account)
    grant_credit_to(member, '3.00')
    sign_in_to_target(member)
    order = buy_plan(cash_plan, 'cash', parts: { store_credit: '3.00' })

    sign_in_to_target(steward_account)
    open_sale(order[:number])
    with_jobs do
      click_button 'billing-sale-return-credit-btn'
      expect_notice
    end
    sign_in_to_target(member)
    visit_billing('credit')
    expect(page).to have_css("[id^='usable_']", text: '3.00')
  end

  it 'reports tax and revenue: charts, and a report that can be downloaded and deleted', :aggregate_failures, story: %w[0.9 1.15] do
    pay_by_cash(buyer_account, cash_plan)
    visit "/#{billing_locale}/host/metrics/reports"
    find('#billing-tab', wait: 20).click
    expect(page).to have_css('#chart-billing-revenue canvas', wait: 20)
    expect(page).to have_css('#chart-billing-tax-by-rate canvas')
    expect(page).to have_css("[id^='billing-summary-'][id$='-table']")

    reports = "/#{billing_locale}/host/metrics/billing_reports"
    visit reports
    before_ids = all("[id^='billing_report_']", wait: 3).map { |row| row[:id] }
    find('#billing-report-new-link').click
    fill_in 'billing-report-from', with: 2.months.ago.to_date.iso8601
    fill_in 'billing-report-to', with: Date.current.iso8601
    with_jobs do
      click_button 'billing-report-submit'
      expect(page).to have_no_css('#billing-report-form', wait: 20)
    end
    made = new_report_row(reports, before_ids)
    accept_confirm { find("##{made} button, ##{made} input[type=submit]", match: :first).click }
    expect(page).to have_no_css("##{made}", wait: 20)
  end

  def new_report_row(path, before_ids)
    12.times do
      visit path
      made = (all("[id^='billing_report_']", wait: 3).map { |row| row[:id] } - before_ids).first
      return made if made && page.has_css?("##{made} a[href*='download']", wait: 2)

      sleep 3
    end
    raise 'the report was never ready to download'
  end
end
