# frozen_string_literal: true

require 'rails_helper'

# In a real browser: a buyer types a Newfoundland address at checkout, the order carries the HST line and the
# registration number, and a buyer with no taxable place sees no tax.
RSpec.describe 'Billing tax display', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with a fully configured billing platform'

  it 'adds HST for a Newfoundland address and shows the registration number', :aggregate_failures do
    capybara_login_as_user
    order = place_checkout('cash', target: monthly_plan)
    expect(page).to have_css('#billing-summary-order', text: 'HST (15%)')
    expect(page).to have_content('Total CA$11.50')
    expect(page).to have_content('123456789RT0001')
    expect(order.reload.tax_lines.sum(:amount_cents)).to eq(150)
    expect_axe_clean
  end

  it 'shows the same tax to the steward on the sale', :aggregate_failures do
    capybara_login_as_user
    order = place_checkout('cash', target: monthly_plan)
    sign_in_as(:steward)
    visit_billing("sales/#{order.id}")
    expect(page).to have_content('HST (15%)')
    expect(page).to have_content('CA$11.50')
  end

  it 'adds GST and QST for a Quebec address', :aggregate_failures do
    qc = tax_geography_state('CA', 'QC')
    host_platform.billing_tax_registrations.find_or_create_by!(country_iso: 'CA', region_code: 'QC',
                                                               registration_number: '1234567890TQ0001') do |r|
      r.assign_attributes(status: 'registered', effective_from: 1.year.ago)
    end
    capybara_login_as_user
    place_checkout('cash', target: monthly_plan, state: qc.name)
    expect(page).to have_css('#billing-summary-order', text: 'GST')
    expect(page).to have_css('#billing-summary-order', text: 'QST')
    expect(page).to have_content('1234567890TQ0001')
  end

  it 'adds no tax for a place the registrations do not cover', :aggregate_failures do
    us = tax_geography_country('US')
    us.update!(name: 'United States')
    tax_geography_state('US', 'TX').update!(name: 'Texas')
    capybara_login_as_user
    order = place_checkout('cash', target: monthly_plan, country: 'United States', state: 'Texas')
    expect(order.reload.tax_lines).to be_empty
    expect(page).to have_content('Total CA$10.00')
    expect(page).to have_no_content('HST')
  end
end
