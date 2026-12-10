# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable RSpec/NoExpectationExample
# Not run in normal CI (needs RUN_DOCS_SCREENSHOTS=1 and a browser):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/billing_offline_journeys_spec.rb'
# Drives matrix rows B1 to B3, B8, C3, D2 to D6 (see docs/billing/browser_coverage_matrix.md).
RSpec.describe 'Documentation screenshots for offline purchases and tax', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with a fully configured billing platform'

  before { skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1' }

  def placed(method, region: 'NL')
    place_order(buyer:, payment_method: method, tax_address: { country_iso: 'CA', region_code: region },
                line_items: [{ purchasable: monthly_plan }])
  end

  def shot(name, role, path, target, title, bullet) # rubocop:disable Metrics/ParameterLists
    capture_billing_shot(name, target:, title:, bullet:, metadata: { role: }) do
      role == :buyer ? capybara_login_as_user : capybara_login_as_platform_manager
      visit path
    end
  end

  %w[cash cheque etransfer].each do |method|
    it "captures the buyer and steward views of a #{method} order" do
      order = placed(method)
      offline = order.offline_payments.first
      shot("billing_offline_#{method}_buyer", :buyer, billing_path("orders/#{order.id}"), "#billing-offline-instructions-#{offline.id}",
           'How to pay', 'The instructions for this way of paying, and what the hold is.')
      shot("billing_offline_#{method}_steward", :steward, billing_path("sales/#{order.id}"), "#billing-offline-confirm-btn-#{offline.id}",
           'Mark it received', 'A steward confirms the payment after checking it arrived.')
    end
  end

  it 'captures the payments queue' do
    placed('cash')
    shot('billing_offline_queue', :steward, billing_path('offline_payments'), '#billing-offline-queue', 'Waiting for a steward',
         'Every payment a person still has to confirm.')
  end

  it 'captures the tax rows for Newfoundland, Quebec and a place with no tax' do
    host_platform.billing_tax_registrations.find_or_create_by!(country_iso: 'CA', region_code: 'QC',
                                                               registration_number: '1234567890TQ0001') do |r|
      r.assign_attributes(status: 'registered', effective_from: 1.year.ago)
    end
    nl = placed('cash')
    qc = placed('cash', region: 'QC')
    none = place_order(buyer:, payment_method: 'cash', tax_address: { country_iso: 'US', region_code: 'TX' },
                       line_items: [{ purchasable: monthly_plan }])
    { nl:, qc:, none: }.each do |key, order|
      shot("billing_tax_#{key}_order", :buyer, billing_path("orders/#{order.id}"), '#billing-summary-order', 'Order summary',
           'The tax rows for this place, or none, and the total.')
    end
  end
end
# rubocop:enable RSpec/NoExpectationExample
