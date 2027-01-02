# frozen_string_literal: true

# Capture command (run from repo root):
#   RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec \
#     spec/docs_screenshots/better_together/oidc_sign_out_and_clients_spec.rb

require 'rails_helper'

RSpec.describe 'Documentation screenshots for provider sign-out and sign-in apps', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = configure_host_platform
  end

  after { Current.platform = nil }

  def capture_both(name, selector:, title:, description:, &)
    metadata = { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'identity_provider', flow: name,
                 source_spec: self.class.metadata[:file_path] }
    callout = { id: name, selector:, title:, bullets: [description] }
    narrative = { title:, journey_step: description, audience: %w[end_user platform_manager developer],
                  callouts: [{ id: name, title:, description: }],
                  accessibility_notes: 'Controls are labelled and reachable by keyboard.' }

    BetterTogether::CapybaraScreenshotEngine.capture(name, device: :both, metadata:, callouts: [callout], narrative:,
                                                     &)
    BetterTogether::CapybaraScreenshotEngine.capture("#{name}_plain", device: :both, metadata:, &)
  end

  # Signs in as a manager and scrolls the captured part into the frame.
  def show(selector)
    capybara_login_as_platform_manager
    visit yield(oidc_logout_client)
    execute_script('document.querySelector(arguments[0]).scrollIntoView({block: "center", behavior: "instant"})', selector)
    expect(page).to have_css(selector)
  end

  it 'captures the sign-out confirmation' do # rubocop:disable RSpec/NoExpectationExample
    capture_both('oidc_end_session', selector: '#oidc-end-session-actions', title: 'Sign-out confirmation',
                                     description: 'An app asked to sign the person out; nothing happens until they agree.') do
      show('#oidc-end-session') { |client| oidc_end_session_path(client) }
    end
  end

  it 'captures the signed-out page' do # rubocop:disable RSpec/NoExpectationExample
    capture_both('oidc_signed_out', selector: '#oidc-signed-out-message', title: 'Signed out',
                                    description: 'Shown when the app gave no registered address to return to.') do
      show('#oidc-end-session') do |client|
        "#{BetterTogether.route_scope_path}/api/oauth/end_session?client_id=#{client.uid}"
      end
      find_by_id('oidc-end-session-confirm').click
      expect(page).to have_css('#oidc-signed-out')
    end
  end

  it 'captures the sign-in fields of the app form' do # rubocop:disable RSpec/NoExpectationExample
    capture_both('oidc_client_form', selector: '#oauth-application-sign-in', title: 'Who can sign in',
                                     description: 'A manager limits an app to a community and lists sign-out addresses.') do
      show('#oauth-application-sign-in') do |client|
        better_together.edit_personal_oauth_application_path(client, locale: I18n.default_locale)
      end
    end
  end

  it 'captures the details another app needs' do # rubocop:disable RSpec/NoExpectationExample
    capture_both('oidc_client_details', selector: '#oauth-application-sign-in-details', title: 'Setup details',
                                        description: 'The issuer and discovery address to copy into the other app.') do
      show('#oauth-application-sign-in-details') do |client|
        better_together.personal_oauth_application_path(client, locale: I18n.default_locale)
      end
    end
  end
end
