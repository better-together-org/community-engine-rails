# frozen_string_literal: true

require 'rails_helper'

# In a real browser, as the steward: switching payment methods on and off and editing how to pay, adding and editing a tax
# registration, making a promotion and switching it, and a member redeeming the code it gave.
RSpec.describe 'Billing steward setup, tax registrations and promotions', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with a fully configured billing platform'

  before do
    Current.platform = host_platform
    sign_in_as(:steward)
  end

  after { Current.platform = nil }

  # A saved change lands on the billing overview or on the screen's own list; go on from the screen being worked on.
  def back_to(tail)
    expect(page).to have_current_path(%r{/billing(/#{Regexp.escape(tail)})?(\?.*)?\z}, wait: 10)
    visit_billing(tail)
  end

  it 'edits how to pay by cheque and switches it off and on again (E2, E3)', :aggregate_failures do
    visit_billing('processor_settings')
    expect(page).to have_css('#billing-processor-settings-table')
    expect_axe_clean
    find('#billing-processor-edit-cheque').click
    expect(page).to have_css('#billing-processor-setting-form')
    field = find('#billing-processor-setting-fields textarea, #billing-processor-setting-fields input', match: :first)
    field.set('Make cheques out to Test Host Community')
    uncheck 'billing-processor-enable-cheque', allow_label_click: true
    click_button 'billing-processor-setting-save-btn'
    back_to('processor_settings')
    expect(host_platform.billing_processor_settings.find_by!(processor: 'cheque')).not_to be_enabled

    find('#billing-processor-edit-cheque').click
    check 'billing-processor-enable-cheque', allow_label_click: true
    click_button 'billing-processor-setting-save-btn'
    back_to('processor_settings')
    expect(host_platform.billing_processor_settings.find_by!(processor: 'cheque')).to be_enabled
  end

  it 'adds a tax registration for a province and edits it (E12)', :aggregate_failures do
    visit_billing('tax_registrations')
    expect(page).to have_css('#billing-tax-registrations-table')
    click_link 'billing-tax-registration-new-link'
    expect(page).to have_css('#billing-tax-registration-form')
    pick_geography(:country, 'Canada', prefix: 'billing_tax_registration')
    pick_geography(:state, 'Quebec', prefix: 'billing_tax_registration')
    fill_in 'billing-tax-registration-number', with: '987654321RT0001'
    fill_in 'billing-tax-registration-from', with: Date.current.to_s
    expect_axe_clean
    click_button 'billing-tax-registration-submit'
    back_to('tax_registrations')
    expect(page).to have_css('#billing-tax-registrations-table', text: 'CA-QC')

    registration = host_platform.billing_tax_registrations.find_by!(region_code: 'QC')
    find("##{ActionView::RecordIdentifier.dom_id(registration)}-edit-link").click
    select 'Prices include tax'.then { |text| text }, from: 'billing-tax-registration-prices'
    click_button 'billing-tax-registration-submit'
    back_to('tax_registrations')
    expect(registration.reload.prices_include_tax).to be(true)
  end

  it 'makes a promotion, switches it, and a member redeems its code (E13, C18)', :aggregate_failures do
    visit_billing('promotions')
    click_link 'new-promotion-btn'
    expect(page).to have_css('#billing-promotion-form')
    fill_in 'billing-promotion-name', with: 'Welcome credit'
    fill_in 'billing-promotion-amount', with: '5.00'
    fill_in 'billing-promotion-max', with: '2'
    expect_axe_clean
    click_button 'billing-promotion-save-btn'
    expect(page).to have_css('#billing-promotion-code-display', wait: 10)
    code = find('#billing-promotion-code-display').text.strip
    promotion = host_platform.billing_promotions.order(:created_at).last
    visit_billing('promotions')
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(promotion)}", text: 'Welcome credit')

    find("##{ActionView::RecordIdentifier.dom_id(promotion, :deactivate_btn)}").click
    back_to('promotions')
    expect(promotion.reload).not_to be_active
    find("##{ActionView::RecordIdentifier.dom_id(promotion, :activate_btn)}").click
    back_to('promotions')
    expect(promotion.reload).to be_active

    sign_in_as(:buyer)
    visit_billing('credit')
    fill_in 'billing-promotion-code', with: code
    click_button 'billing-promotion-redeem-btn'
    expect(page).to have_css('.alert', wait: 10)
    expect(page).to have_content('5.00')
  end
end
