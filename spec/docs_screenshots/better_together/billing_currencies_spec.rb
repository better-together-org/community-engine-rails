# frozen_string_literal: true

require 'rails_helper'

# Not run in normal CI (needs RUN_DOCS_SCREENSHOTS=1 and a browser):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/billing_currencies_spec.rb'
# The identifiers it targets are locked by spec/dom_contracts/billing_currencies_spec.rb.
RSpec.describe 'Documentation screenshots for billing currencies', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with clean billing processors'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'

  let(:host_platform) { configure_host_platform }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    host_platform.update!(billing_currency_settings: { 'enabled' => %w[CAD USD], 'primary' => 'CAD' })
  end

  after do
    host_platform.update!(billing_currency_settings: {})
    Current.platform = nil
  end

  def screenshot_metadata(flow:)
    { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'billing_currencies', flow:,
      source_spec: self.class.metadata[:file_path] }
  end

  it 'captures choosing the currencies and the default' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'billing_currencies_edit',
      device: :both,
      metadata: screenshot_metadata(flow: 'billing_currencies_edit'),
      callouts: [{ id: 'enabled', selector: '#billing-currencies-enabled', title: 'Currencies in use',
                   avoid_container_selector: 'main',
                   bullets: ['Prices, plans, promotions and store credit can only use these.'] },
                 { id: 'primary', selector: '#billing-currencies-primary', title: 'Default currency',
                   avoid_container_selector: 'main',
                   bullets: ['New prices and credit grants start with this one.'] }],
      narrative: {
        title: 'Currencies',
        audience: %w[platform_organizer],
        journey_step: 'As a platform organizer, I choose the currencies my platform sells in and which one is the default.',
        callouts: [{ id: 'enabled', title: 'Currencies in use', description: 'A multi-select of the currencies the platform uses.' },
                   { id: 'primary', title: 'Default', description: 'The currency new prices and store credit start with.' }],
        accessibility_notes: 'Both selects have visible labels and hints.'
      }
    ) do
      capybara_login_as_platform_manager
      visit "/#{I18n.default_locale}/billing/currencies/edit"
      expect(page).to have_css('#billing-currencies-form')
    end
  end

  it 'captures the summary on the payment methods page' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'billing_currencies_summary',
      device: :both,
      metadata: screenshot_metadata(flow: 'billing_currencies_summary'),
      callouts: [{ id: 'summary', selector: '#billing-currencies-summary', title: 'Currencies',
                   avoid_container_selector: 'main',
                   bullets: ['The currencies in use and the default, with a link to change them.'] }]
    ) do
      capybara_login_as_platform_manager
      visit "/#{I18n.default_locale}/billing/processor_settings"
      expect(page).to have_css('#billing-currencies-summary')
    end
  end
end
