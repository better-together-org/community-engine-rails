# frozen_string_literal: true

require 'rails_helper'

# ID-1, AL-1: a person sees which app is asking and can answer, accessibly, in every locale.
RSpec.describe 'Consent to sign in to another app', :accessibility, :js, :no_auth, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  it 'reaches the other app after Allow, under the enforced content security policy' do
    capybara_login_as_platform_manager
    path = oidc_consent_path(locale: I18n.default_locale)
    visit path
    # A second origin served by the same test server stands in for the other app.
    server = Capybara.current_session.server
    other = server.host == 'localhost' ? '127.0.0.1' : 'localhost'
    callback = "http://#{other}:#{server.port}/oidc-callback"
    client = BetterTogether::OauthApplication.order(:created_at).last
    client.update_columns(redirect_uri: callback) # rubocop:disable Rails/SkipsModelValidations
    visit path.sub(CGI.escape('https://client.example.test/callback'), CGI.escape(callback))

    find_by_id('oidc-consent-allow').click

    # CE itself answers the callback path and adds a locale, so only the address reached is checked.
    expect(page).to have_current_path(%r{\Ahttp://#{other}:#{server.port}/.*oidc-callback}, url: true, wait: 10)
  end

  %w[en es fr uk].each do |locale|
    it "asks for consent and passes axe in #{locale}" do
      capybara_login_as_platform_manager
      visit oidc_consent_path(locale:)

      expect(page).to have_css('#oidc-consent-allow')
      expect(page).to be_axe_clean.within('#oidc-consent')
                                  .according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
    end
  end
end
