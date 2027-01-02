# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable RSpec/NoExpectationExample
# Not run in normal CI (needs RUN_DOCS_SCREENSHOTS=1 and a browser):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/billing_sales_journeys_spec.rb'
# Drives matrix rows D9, D10, D12, D13, D14, D15.
RSpec.describe 'Documentation screenshots for sales, walk-up sales and refund requests', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with a fully configured billing platform'

  before { skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1' }

  def shot(name, path, target, title, bullet) # rubocop:disable Metrics/ParameterLists
    capture_billing_shot(name, target:, title:, bullet:, metadata: { role: :steward }) do
      capybara_login_as_platform_manager
      visit path
    end
  end

  def order_for_sale
    place_order(buyer:, purpose: 'subscription', payment_method: 'cash', tax_address: { country_iso: 'CA', region_code: 'NL' },
                line_items: [{ purchasable: monthly_plan }])
  end

  it 'captures the sales list, a sale and the return of credit' do
    give_buyer_credit(5000)
    order = order_for_sale
    BetterTogether::Billing::Orders::AddPayment.call(order:, payment_method: 'store_credit', amount_cents: 300, idempotency_key: 'shot')
    shot('billing_sales_list', billing_path('sales'), '#billing-sales-table', 'Sales', 'Every sale, newest first.')
    shot('billing_sale_return', billing_path("sales/#{order.id}"), '#billing-sale-return-parts', 'Return what was paid',
         'Give back credit before cancelling an unfinished sale.')
  end

  it 'captures the walk-up form and the refund request decision' do
    shot('billing_walk_up_form', billing_path('walk_up_sale/new'), '#billing-walk-up-form', 'Walk-up sale',
         'Pick a member, or give a name and email for someone new.')
    order = order_for_sale
    perform_enqueued_jobs { BetterTogether::Billing::OfflinePayments::Transition.receive(order.offline_payments.first, by: steward) }
    request = order.reload.refund_requests.create!(requester: buyer, reason: 'requested_by_buyer', amount_cents: 500, currency: 'CAD',
                                                   details: 'Unused')
    shot('billing_refund_requests_queue', billing_path('refund_requests'), '#billing-refund-requests-table', 'Refund requests',
         'Pending requests wait here for a decision.')
    shot('billing_refund_decision', billing_path("refund_requests/#{request.id}"), '#billing-refund-decision-form', 'Decide',
         'Approve, with an amount and a note, or decline with a note.')
  end
end
# rubocop:enable RSpec/NoExpectationExample
