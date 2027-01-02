# frozen_string_literal: true

require 'rails_helper'

# ID-3, ST-1, ST-2, AL-1: signing out at the provider, and registering who may sign in, accessibly.
RSpec.describe 'Signing out of the provider', :accessibility, :js, :no_auth, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  def expect_accessible(selector)
    expect(page).to be_axe_clean.within(selector).according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  it 'returns to the other app after confirming, under the enforced content security policy' do
    capybara_login_as_platform_manager
    # A second origin served by the same test server stands in for the other app.
    visit '/'
    server = Capybara.current_session.server
    other = server.host == 'localhost' ? '127.0.0.1' : 'localhost'
    client = oidc_logout_client(redirect_origin: 'https://client.example.test')
    address = "http://#{other}:#{server.port}/oidc-signed-out"
    client.update_columns(post_logout_redirect_uris: address) # rubocop:disable Rails/SkipsModelValidations

    visit oidc_end_session_path(client.reload)
    find_by_id('oidc-end-session-confirm').click

    expect(page).to have_current_path(%r{\Ahttp://#{other}:#{server.port}/.*oidc-signed-out}, url: true, wait: 10)
  end

  %w[en es fr uk].each do |locale|
    it "passes axe on the confirmation and signed-out pages in #{locale}" do
      capybara_login_as_platform_manager
      client = oidc_logout_client
      path = "#{BetterTogether.route_scope_path}/api/oauth/end_session?client_id=#{client.uid}&locale=#{locale}"

      visit path
      expect(page).to have_css('#oidc-end-session-confirm')
      expect_accessible('#oidc-end-session')

      find_by_id('oidc-end-session-confirm').click
      expect(page).to have_css('#oidc-signed-out')
      expect_accessible('#oidc-signed-out')
    end

    it "passes axe on the sign-in fields of the app form in #{locale}" do
      capybara_login_as_platform_manager
      client = oidc_logout_client

      visit better_together.edit_personal_oauth_application_path(client, locale:)

      expect(page).to have_css('#oauth-application-sign-in')
      expect_accessible('#oauth-application-sign-in')
    end
  end
end
