# frozen_string_literal: true

# Capture command (run from repo root):
#   RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec \
#     spec/docs_screenshots/better_together/oidc_sign_in_refused_spec.rb

require 'rails_helper'

RSpec.describe 'Documentation screenshots for a refused sign-in', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = configure_host_platform
  end

  after { Current.platform = nil }

  it 'captures the refusal page' do # rubocop:disable RSpec/NoExpectationExample
    name = 'oidc_sign_in_refused'
    metadata = { locale: I18n.default_locale, role: 'member', feature_set: 'identity_provider', flow: name,
                 source_spec: self.class.metadata[:file_path] }
    callout = { id: 'reason', selector: '#oidc-sign-in-refused .oidc-refusal-reason', title: 'Why',
                bullets: ['A plain reason. No code is issued to the other app.'] }
    narrative = { title: 'Sign-in refused', journey_step: 'As a member, I learn why an app did not let me in.',
                  audience: %w[end_user platform_manager developer],
                  callouts: [{ id: callout[:id], title: callout[:title], description: callout[:bullets].join(' ') }],
                  accessibility_notes: 'The reason is announced as an alert.' }
    capture = lambda do
      capybara_login_as_platform_manager
      visit better_together.oidc_refusal_path(locale: I18n.default_locale, reason: 'not_a_member')
      expect(page).to have_css('#oidc-sign-in-refused')
    end

    BetterTogether::CapybaraScreenshotEngine.capture(name, device: :both, metadata:, callouts: [callout], narrative:,
                                                     &capture)
    BetterTogether::CapybaraScreenshotEngine.capture("#{name}_plain", device: :both, metadata:, &capture)
  end
end
