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
    # The newest one: an interrupted earlier run can leave an app of the same name behind.
    BetterTogether::OauthApplication.where(name: 'Partner app').order(:created_at).last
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

  it 'gives an app with every scope unticked the default scope' do
    application = register
    patch routes.personal_oauth_application_path(application, locale: I18n.default_locale),
          params: { oauth_application: { scopes: [''] } }

    expect(application.reload.scopes.to_a).to eq(Doorkeeper.config.default_scopes.to_a)
  end

  def api_register(email)
    token = api_sign_in_and_get_token(BetterTogether::User.find_by(email:))
    post "#{BetterTogether.route_scope_path}/api/oauth_applications",
         params: { oauth_application: { name: 'API app', redirect_uri: 'https://client.example.test/callback',
                                        scopes: 'read', community_id: BetterTogether::Platform.find_by(host: true).community.id,
                                        post_logout_redirect_uris: ['https://client.example.test/signed-out'] } },
         headers: { 'Authorization' => "Bearer #{token}" }, as: :json
    JSON.parse(response.body)['application']
  end

  describe 'through the API' do
    let(:community) { BetterTogether::Platform.find_by(host: true).community }
    let(:address) { 'https://client.example.test/signed-out' }

    it 'keeps the community limit and sign-out addresses a manager sends' do
      body = api_register('manager@example.test')

      expect(body).to include('community_id' => community.id, 'post_logout_redirect_uris' => [address])
    end

    it 'refuses a community limit that names no community, leaving the old one in place' do
      id = api_register('manager@example.test')['id']
      token = api_sign_in_and_get_token(BetterTogether::User.find_by(email: 'manager@example.test'))

      ['family-circle', SecureRandom.uuid, false].each do |value|
        patch "#{BetterTogether.route_scope_path}/api/oauth_applications/#{id}",
              params: { oauth_application: { community_id: value } },
              headers: { 'Authorization' => "Bearer #{token}" }, as: :json

        expect(response).to have_http_status(:unprocessable_content), value
      end
      expect(BetterTogether::OauthApplication.find(id).community_id).to be_present
    end

    it 'ignores them from anyone else' do
      create(:better_together_user, :confirmed, email: 'member@example.test', password: 'SecureTest123!@#')

      body = api_register('member@example.test')

      expect(body).to include('community_id' => nil, 'post_logout_redirect_uris' => [])
    end
  end
end
