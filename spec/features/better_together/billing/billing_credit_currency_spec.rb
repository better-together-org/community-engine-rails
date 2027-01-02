# frozen_string_literal: true

require 'rails_helper'

# In a real browser, as the steward giving store credit: the currency starts as the platform's primary one and offers only the enabled ones.
RSpec.describe 'Billing credit currency', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with a fully configured billing platform'

  before do
    Current.platform = host_platform
    host_platform.update!(billing_currency_settings: { 'enabled' => %w[CAD EUR], 'primary' => 'EUR' })
  end

  after do
    host_platform.reload.update!(billing_currency_settings: {})
    Current.platform = nil
  end

  it 'starts on the primary currency, offers only the enabled ones and gives credit in it (BF2)', :aggregate_failures do
    sign_in_as(:steward)
    visit_billing("credit_accounts?person_id=#{buyer.id}")

    expect(page).to have_select('billing-credit-grant-currency', selected: 'EUR', options: %w[CAD EUR], wait: 10)
    expect_axe_clean
    fill_in 'billing-credit-grant-amount', with: '5.00'
    click_and_confirm('#billing-credit-grant-btn')

    expect(page).to have_css('.alert', wait: 15)
    expect(host_platform.billing_credit_accounts.find_by!(holder: buyer).currency).to eq('EUR')
  end
end
