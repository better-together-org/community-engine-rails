# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable RSpec/NoExpectationExample
# Not run in normal CI (needs RUN_DOCS_SCREENSHOTS=1 and a browser):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/billing_credit_journeys_spec.rb'
# Drives matrix rows B4, B5, C6, C17, E14.
RSpec.describe 'Documentation screenshots for store credit and part payments', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers
  include BetterTogether::BillingAddressHelpers

  include_context 'with a fully configured billing platform'

  before { skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1' }

  def shot(name, role, path, target, title, bullet) # rubocop:disable Metrics/ParameterLists
    capture_billing_shot(name, target:, title:, bullet:, metadata: { role: }) do
      role == :buyer ? capybara_login_as_user : capybara_login_as_platform_manager
      visit path
    end
  end

  # The way-to-pay step comes after the billing address, so the buyer arrives with one chosen.
  def method_step_path = "#{billing_path('checkout/new')}?plan_id=#{monthly_plan.id}&billing_address_id=#{create_billing_address_for(buyer).id}"

  def unpaid_order
    place_order(buyer:, payment_method: 'cash', tax_address: { country_iso: 'CA', region_code: 'NL' },
                line_items: [{ purchasable: monthly_plan }])
  end

  it 'captures the steward credit screens' do
    shot('billing_credit_lookup', :steward, billing_path('credit_accounts'), '#billing-credit-lookup-form', 'Find a person',
         'Search by name to open their store credit.')
  end

  it 'captures the buyer credit page and the store credit choice' do
    give_buyer_credit(5000)
    shot('billing_credit_buyer', :buyer, billing_path('credit'), '#billing-credit-page', 'Your store credit',
         'Lots, what is left and when each expires.')
    shot('billing_checkout_store_credit', :buyer, method_step_path, '#billing-checkout-method-store_credit',
         'Pay with store credit', 'Offered when the credit covers the order.')
  end

  it 'captures the part payment fields and the add-a-payment card' do
    shot('billing_checkout_parts', :buyer, method_step_path, '#billing-checkout-parts-hint',
         'Pay part another way', 'An amount beside a method pays that much with it.')
    order = unpaid_order
    shot('billing_order_add_payment', :buyer, billing_path("orders/#{order.id}"), '#billing-order-add-payment', 'Add a payment',
         'Pay the rest, or part of it, a different way.')
  end
end
# rubocop:enable RSpec/NoExpectationExample
