# frozen_string_literal: true

require 'rails_helper'

# Not run in normal CI (needs RUN_DOCS_SCREENSHOTS=1 and a browser):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec \
#     spec/docs_screenshots/better_together/billing_readiness_tax_registration_spec.rb'
# The identifiers it targets are locked by spec/dom_contracts/billing_readiness_tax_registration_spec.rb.
RSpec.describe 'Documentation screenshots for the readiness warning about a missing tax registration', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with orders fixtures'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    create(:better_together_billing_tax_rate, platform: host_platform)
  end

  after do
    Current.platform = nil
    [host_platform.billing_tax_rates, host_platform.billing_tax_zones].each(&:destroy_all)
  end

  it 'captures the checklist warning with the link to the tax registrations' do # rubocop:disable RSpec/NoExpectationExample
    target = '#billing-readiness-tax_registration'
    BetterTogether::CapybaraScreenshotEngine.capture(
      'billing_readiness_tax_registration', device: :both,
                                            metadata: { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'billing_readiness',
                                                        flow: 'billing_readiness_tax_registration',
                                                        source_spec: self.class.metadata[:file_path] },
                                            callouts: [{ id: 'tax_warning', selector: target, title: 'Tax registration warning',
                                                         avoid_container_selector: 'main',
                                                         bullets: ['A warning only: it does not stop the platform being ready.',
                                                                   'Links to the tax registrations screen.'] }]
    ) do
      capybara_login_as_platform_manager
      visit "/#{I18n.default_locale}/billing/agreement_requirements"
      scroll_to(find(target), align: :center)
      expect(page).to have_css(target)
    end
  end
end
