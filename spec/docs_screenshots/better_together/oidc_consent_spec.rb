# frozen_string_literal: true

# Capture command (run from repo root):
#   RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec \
#     spec/docs_screenshots/better_together/oidc_consent_spec.rb

require 'rails_helper'

RSpec.describe 'Documentation screenshots for sign-in consent', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = configure_host_platform
  end

  after { Current.platform = nil }

  it 'captures the consent screen' do # rubocop:disable RSpec/NoExpectationExample
    name = 'oidc_consent'
    metadata = { locale: I18n.default_locale, role: 'member', feature_set: 'identity_provider', flow: name,
                 source_spec: self.class.metadata[:file_path] }
    callout = { id: 'permissions', selector: '#oidc-consent #oauth-permissions', title: 'What is shared',
                bullets: ['The person sees what the other app will get before agreeing.'] }
    narrative = { title: 'Sign-in consent', journey_step: 'As a member, I decide whether an app may use my account.',
                  audience: %w[end_user platform_manager developer],
                  callouts: [{ id: callout[:id], title: callout[:title], description: callout[:bullets].join(' ') }],
                  accessibility_notes: 'Allow and deny are labelled buttons.' }
    capture = lambda do
      capybara_login_as_platform_manager
      visit oidc_consent_path(locale: I18n.default_locale)
      expect(page).to have_css('#oidc-consent-allow')
    end

    BetterTogether::CapybaraScreenshotEngine.capture(name, device: :both, metadata:, callouts: [callout], narrative:,
                                                     &capture)
    BetterTogether::CapybaraScreenshotEngine.capture("#{name}_plain", device: :both, metadata:, &capture)
  end
end
