# frozen_string_literal: true

require 'rails_helper'

# In a real browser: a buyer is offered only the ways of paying they can use, while a steward sees the others listed with the reason.
RSpec.describe 'Billing buyer payment methods', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with a fully configured billing platform'

  before do
    Current.platform = host_platform
    host_platform.billing_processor_settings.find_by!(processor: 'cheque').update!(enabled: false)
  end

  after { Current.platform = nil }

  it 'offers a buyer only the methods that are on and that they can pay with (B13)', :aggregate_failures do
    capybara_login_as_user
    visit(checkout_path(monthly_plan, nil))
    choose_billing_address

    expect(page).to have_css('#billing-checkout-methods', wait: 10)
    %w[cash etransfer].each { |method| expect(page).to have_css("#billing-checkout-method-#{method}:not([disabled])") }
    %w[cheque store_credit].each { |method| expect(page).to have_no_css("#billing-checkout-method-#{method}") }
    expect_axe_clean
  end

  it 'lists the switched-off method to a steward with the reason (B13)', :aggregate_failures do
    sign_in_as(:steward)
    visit(checkout_path(monthly_plan, nil))
    choose_billing_address

    expect(page).to have_css('#billing-checkout-method-cheque[disabled]', wait: 10)
    expect(page).to have_css('#billing-checkout-method-cheque-reason', text: I18n.t('better_together.billing.checkout.unavailable_not_enabled'))
  end
end
