# frozen_string_literal: true

require 'rails_helper'

# ST-1, ST-2: registering a sign-in app through the web form, as the setup guide describes.
RSpec.describe 'Registering a sign-in app', :as_platform_manager do
  let(:routes) { BetterTogether::Engine.routes.url_helpers }
  let(:attributes) do
    { name: 'Partner app', redirect_uri: 'https://client.example.test/callback', confidential: '1',
      scopes: ['', 'openid', 'email', 'profile'], post_logout_redirect_uris: 'https://client.example.test/out' }
  end

  def register
    post routes.personal_oauth_applications_path(locale: I18n.default_locale),
         params: { oauth_application: attributes }
    BetterTogether::OauthApplication.find_by(name: 'Partner app')
  end

  it 'saves the scopes ticked on the form' do
    expect(register.scopes.to_a).to eq(%w[openid email profile])
  end

  it 'shows a secret that works, once' do
    application = register
    follow_redirect!
    secret = parsed_response.at_css('[data-better-together--secret-toggle-target="field"]')['value']

    expect(BetterTogether::OauthApplication.by_uid_and_secret(application.uid, secret)).to eq(application)

    get response.request.path
    expect(response.body).not_to include(secret)
    expect(response.body).to include('oauth-application-secret-hidden')
  end

  it 'gives an app with every scope unticked the default scope, not all of them' do
    application = register
    patch routes.personal_oauth_application_path(application, locale: I18n.default_locale),
          params: { oauth_application: { scopes: [''] } }

    expect(application.reload.scopes.to_a).to eq(Doorkeeper.config.default_scopes.to_a)
  end

  it 'keeps the community limit sent by a manager through the API' do
    community = BetterTogether::Platform.find_by(host: true).community
    token = api_sign_in_and_get_token(BetterTogether::User.find_by(email: 'manager@example.test'))
    post "#{BetterTogether.route_scope_path}/api/oauth_applications",
         params: { oauth_application: { name: 'API app', redirect_uri: 'https://client.example.test/callback',
                                        scopes: 'openid', community_id: community.id } },
         headers: { 'Authorization' => "Bearer #{token}" }, as: :json

    expect(BetterTogether::OauthApplication.find_by(name: 'API app').community).to eq(community)
  end
end
