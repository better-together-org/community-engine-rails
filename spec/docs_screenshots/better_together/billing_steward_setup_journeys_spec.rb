# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable RSpec/NoExpectationExample
# Not run in normal CI (needs RUN_DOCS_SCREENSHOTS=1 and a browser):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/billing_steward_setup_journeys_spec.rb'
# Drives matrix rows E2, E3, E12, E13 and C18.
RSpec.describe 'Documentation screenshots for billing steward setup', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with a fully configured billing platform'

  before { skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1' }

  let!(:promotion) do
    BetterTogether::Billing::Promotions::Create.call(platform: host_platform, actor: steward, name: 'Welcome credit',
                                                     amount_cents: 500, currency: 'CAD', max_redemptions: 2).promotion
  end

  it 'captures the steward setup screens' do
    {
      'billing_journey_payment_methods' => ['processor_settings', '#billing-processor-settings-table', 'Payment methods',
                                            'Switch each way of paying on or off.'],
      'billing_journey_cheque_settings' => ['processor_settings/cheque/edit', '#billing-processor-setting-form', 'How to pay by cheque',
                                            'What the payer is told.'],
      'billing_journey_tax_registrations' => ['tax_registrations', '#billing-tax-registrations-table', 'Tax registrations',
                                              'Where tax is collected.'],
      'billing_journey_promotions' => ['promotions', '#billing-promotions-table', 'Promotions', 'Switch a code on or off.']
    }.each do |name, (tail, target, title, bullet)|
      capture_billing_shot(name, target:, title:, bullet:, metadata: { role: :steward }) do
        capybara_login_as_platform_manager
        visit billing_path(tail)
      end
    end
  end

  it 'captures the member redeeming a code' do
    capture_billing_shot('billing_journey_redeem_code', target: '#billing-promotion-redeem-form', title: 'Redeem a code',
                                                        bullet: 'The credit lands in the balance.', metadata: { role: :buyer }) do
      capybara_login_as_user
      visit billing_path('credit')
    end
  end
end
# rubocop:enable RSpec/NoExpectationExample
