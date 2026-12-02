# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable RSpec/NoExpectationExample
# Not run in normal CI (needs RUN_DOCS_SCREENSHOTS=1 and a browser):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/billing_documents_journeys_spec.rb'
# Drives matrix rows C7 and C8.
RSpec.describe 'Documentation screenshots for billing documents', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with a fully configured billing platform'

  before { skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1' }

  it 'captures the documents and the resend receipt button' do
    clear_enqueued_jobs
    order = place_order(buyer:, purpose: 'subscription', payment_method: 'cash', tax_address: { country_iso: 'CA', region_code: 'NL' },
                        line_items: [{ purchasable: monthly_plan }])
    perform_enqueued_jobs do
      BetterTogether::Billing::OfflinePayments::Transition.receive(order.offline_payments.first, by: steward)
      4.times { perform_enqueued_jobs }
    end
    { 'billing_journey_order_documents' => ["##{ActionView::RecordIdentifier.dom_id(order, :documents)}", 'Invoice and receipt',
                                            'Download as PDF.'],
      'billing_journey_order_resend_receipt' => ['#billing-order-resend-receipt', 'Email the receipt again',
                                                 'Sent only to the buyer.'] }.each do |name, (target, title, bullet)|
      capture_billing_shot(name, target:, title:, bullet:, metadata: { role: :buyer }) do
        capybara_login_as_user
        visit billing_path("orders/#{order.id}")
      end
    end
  end
end
# rubocop:enable RSpec/NoExpectationExample
