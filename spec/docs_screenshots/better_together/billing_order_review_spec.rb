# frozen_string_literal: true

require 'rails_helper'

# Not run in normal CI (needs RUN_DOCS_SCREENSHOTS=1 and a browser):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/billing_order_review_spec.rb'
# The identifiers it targets are locked by spec/dom_contracts/billing_order_review_spec.rb.
RSpec.describe 'Documentation screenshots for an order to review', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with orders fixtures'
  include_context 'with billing switched on'

  let(:buyer) { find_or_create_test_user('user@example.test').person }
  let!(:order) { place_order(line_items: [{ purchasable: plan, quantity: 1 }]) }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    order.update!(review_reason: 'charge_mismatch', calculated_total_cents: order.total_cents + 449, calculated_tax_cents: 449)
  end

  after { Current.platform = nil }

  it 'captures a sale that was charged differently than worked out' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'billing_sale_review',
      device: :both,
      metadata: { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'billing_orders', flow: 'billing_sale_review',
                  source_spec: self.class.metadata[:file_path] },
      callouts: [{ id: 'review', selector: '.billing-order-review', title: 'Check this charge',
                   bullets: ['What was charged and what was worked out, when they differ.'] }]
    ) do
      capybara_login_as_platform_manager
      visit "/#{I18n.default_locale}/billing/sales/#{order.id}"
      expect(page).to have_css('.billing-order-review')
    end
  end
end
