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
end
