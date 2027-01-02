# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable RSpec/NoExpectationExample
# Not run in normal CI (needs RUN_DOCS_SCREENSHOTS=1 and a browser):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/billing_lifecycle_journeys_spec.rb'
# Drives matrix rows A6, B6, B14, C9, C13, C16, E15.
RSpec.describe 'Documentation screenshots for the storefront and subscription lifecycle', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with a fully configured billing platform'

  before { skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1' }

  def shot(name, role, path, target, title, bullet) # rubocop:disable Metrics/ParameterLists
    capture_billing_shot(name, target:, title:, bullet:, metadata: { role: }) do
      role == :buyer ? capybara_login_as_user : capybara_login_as_platform_manager
      visit path
    end
  end

  def live_subscription
    clear_enqueued_jobs # setup left membership mailers queued; only what the payment follows up is run
    order = place_order(buyer:, purpose: 'subscription', payment_method: 'cash', tax_address: { country_iso: 'CA', region_code: 'NL' },
                        line_items: [{ purchasable: monthly_plan }])
    perform_enqueued_jobs do
      BetterTogether::Billing::OfflinePayments::Transition.receive(order.offline_payments.first, by: steward)
      4.times { perform_enqueued_jobs }
    end
    BetterTogether::Billing::SubscriptionTerm.order(:created_at).last
  end

  it 'captures the product page and the free checkout' do
    shot('billing_catalog_product', :buyer, billing_path("catalog/products/#{guide_product.id}"), '#billing-catalog-product-page',
         'A product', 'What it is and what it costs.')
    shot('billing_checkout_free', :buyer, "#{billing_path('checkout/new')}?plan_id=#{free_plan.id}", '#billing-checkout-place-btn',
         'A free plan', 'No way of paying to choose: read the agreements and place the order.')
  end

  it 'captures a plan checkout with an extra' do
    create(:better_together_billing_purchase_requirement, dependent: extra_product, platform: host_platform, prerequisite: monthly_plan)
    shot('billing_checkout_extra', :buyer, "#{billing_path('checkout/new')}?plan_id=#{monthly_plan.id}",
         "##{ActionView::RecordIdentifier.dom_id(extra_price, :add_on)}", 'An extra', 'Added to the same order, and the total changes.')
  end

  it 'captures the subscription, its renewal method and what it gives' do
    monthly_plan.grants.create!(platform_id: host_platform.id, kind: 'feature_access', position: 0,
                                parameters: { 'feature_key' => 'device_permissions', 'access_level' => 'beta' })
    term = live_subscription
    shot('billing_subscription_detail', :buyer, billing_path("subscriptions/#{term.id}"), '#subscription-method', 'Renewal method',
         'How later invoices are paid.')
    shot('billing_subscription_change_method', :buyer, billing_path("subscriptions/#{term.id}"), '#subscription-method-change-form',
         'Change it', 'Takes effect from the next renewal.')
    shot('billing_entitlements_buyer', :buyer, billing_path('entitlements'), '#billing-entitlements-page', 'My access',
         'What the subscription gives you.')
    shot('billing_allowances_steward', :steward, billing_path('allowances'), '#billing-allowances-page', 'Allowances',
         'The steward sets how each allowance is enforced.')
  end
end
# rubocop:enable RSpec/NoExpectationExample
