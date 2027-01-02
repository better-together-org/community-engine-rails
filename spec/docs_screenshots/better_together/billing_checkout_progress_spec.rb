# frozen_string_literal: true

require 'rails_helper'

# Not run in normal CI (needs RUN_DOCS_SCREENSHOTS=1 and a browser):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/billing_checkout_progress_spec.rb'
# The identifiers it targets are locked by spec/dom_contracts/billing_checkout_spec.rb.
RSpec.describe 'Documentation screenshots for the checkout progress bar', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers
  include BetterTogether::BillingAddressHelpers

  include_context 'with orders fixtures'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'

  let(:cash_plan) do
    create(:better_together_billing_price, product: create(:better_together_billing_product, platform: host_platform, name: 'Garden plot'),
                                           currency: 'USD', amount_cents: 2500)
  end

  let(:address) { create_billing_address_for(BetterTogether::User.find_by!(email: 'manager@example.test').person) }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    host_platform.billing_processor_settings.create!(processor: 'cash', enabled: true, acknowledge: true,
                                                     settings: { 'instructions' => 'At the hall' })
    purchase_agreements_for(host_platform)
  end

  after { Current.platform = nil }

  def capture(name, title:, bullet:, &setup)
    BetterTogether::CapybaraScreenshotEngine.capture(
      name,
      device: :both,
      metadata: { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'billing_checkout', flow: name,
                  source_spec: self.class.metadata[:file_path] },
      callouts: [{ id: 'progress', selector: '#billing-checkout-progress', title:, position: 'below', bullets: [bullet] }]
    ) do
      capybara_login_as_platform_manager
      instance_exec(&setup)
      expect(page).to have_css('#billing-checkout-progress')
      scroll_to(find('#billing-checkout-progress'), align: :center)
    end
  end

  def checkout_url(extra = '') = "/#{I18n.default_locale}/billing/checkout/new?price_id=#{cash_plan.id}#{extra}"

  it 'captures the progress bar on the review step' do # rubocop:disable RSpec/NoExpectationExample
    capture('billing_checkout_progress_review', title: 'Where you are', bullet: 'Review what you are buying; the billing address comes next.') do
      visit checkout_url
    end
  end

  it 'captures the progress bar on the billing address step' do # rubocop:disable RSpec/NoExpectationExample
    capture('billing_checkout_progress_address', title: 'Where you are', bullet: 'Review is done; choose where you are billed.') do
      visit checkout_url('&step=address')
    end
  end

  it 'captures the progress bar on the payment method step' do # rubocop:disable RSpec/NoExpectationExample
    capture('billing_checkout_progress_method', title: 'Where you are', bullet: 'The address is chosen, so tax is known; choose how to pay.') do
      visit checkout_url("&billing_address_id=#{address.id}")
    end
  end

  it 'captures the progress bar on the agreements step' do # rubocop:disable RSpec/NoExpectationExample
    capture('billing_checkout_progress_agreements', title: 'Where you are', bullet: 'Accept the agreements, then place the order.') do
      visit checkout_url("&billing_address_id=#{address.id}&payment_method=cash")
    end
  end

  it 'captures the progress bar on the order page while payment is due' do # rubocop:disable RSpec/NoExpectationExample
    capture('billing_checkout_progress_pay', title: 'Where you are', bullet: 'The order is placed; paying is the last step.') do
      order = place_order(buyer: BetterTogether::User.find_by!(email: 'manager@example.test').person)
      visit "/#{I18n.default_locale}/billing/orders/#{order.id}"
    end
  end
end
