# frozen_string_literal: true

require 'rails_helper'

# DOM contract for provider sign-out and for the sign-in parts of an app's screens.
RSpec.describe 'Provider sign-out DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  let!(:client) { oidc_logout_client }
  let(:routes) { BetterTogether::Engine.routes.url_helpers }

  it 'asks for confirmation, carrying the request into the form' do
    get oidc_end_session_path(client)

    expect(parsed_response.at_css('#oidc-end-session #oidc-end-session-prompt').text).to include('Partner app')
    expect(parsed_response.at_css('#oidc-end-session-form input[name=client_id]')['value']).to eq(client.uid)
    expect(parsed_response.at_css('#oidc-end-session-confirm')).to be_present
    expect(parsed_response.at_css('#oidc-end-session-cancel')).to be_present
  end

  it 'offers the community limit and sign-out addresses on the app form' do
    get routes.edit_personal_oauth_application_path(client, locale: I18n.default_locale)
    form = parsed_response.at_css('#oauth-application-sign-in')

    expect(form.at_css('select[name="oauth_application[community_id]"]')).to be_present
    expect(form.at_css('textarea[name="oauth_application[post_logout_redirect_uris]"]').text.strip)
      .to eq('https://client.example.test/oidc-signed-out')
  end

  it 'shows what the other app needs to be configured' do
    get routes.personal_oauth_application_path(client, locale: I18n.default_locale)
    details = parsed_response.at_css('#oauth-application-sign-in-details')

    %w[issuer discovery community post-logout].each do |part|
      expect(details.at_css("#oauth-application-#{part}")).to be_present
    end
    expect(parsed_response.at_css('#oauth-application-secret-hidden')).to be_present
  end
end
