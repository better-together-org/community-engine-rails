# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'OAuth applications from developer settings', :as_user do
  let(:locale) { I18n.default_locale }
  let(:user) { BetterTogether::User.find_by(email: 'user@example.test') }
  let(:person) { user.person }
  let(:host_platform) { BetterTogether::Platform.find_by(host: true) || create(:better_together_platform, :host) }
  let(:collection_path) { better_together.personal_oauth_applications_path(locale:) }
  let(:attributes) { { name: 'Member App', redirect_uri: 'https://example.com/callback', scopes: ['read'] } }

  before { host_platform.update!(feature_gate_rollouts: { 'developer_settings' => 'stable' }) }

  def form_action
    Nokogiri::HTML(response.body).at_css('form[id*="oauth_application"]')['action']
  end

  def offered
    Nokogiri::HTML(response.body).css('input[type="checkbox"][name="oauth_application[scopes][]"]').pluck('value')
  end

  it 'creates, edits, updates and deletes through the personal routes' do
    get better_together.new_personal_oauth_application_path(locale:)
    expect(form_action).to eq(collection_path)
    expect(offered).to include('read')
    expect(offered).not_to include('admin', 'mcp_access', 'openid', 'email', 'profile')

    post form_action, params: { oauth_application: attributes }
    application = BetterTogether::OauthApplication.find_by!(name: 'Member App', owner: person)
    member_path = better_together.personal_oauth_application_path(application, locale:)
    edit_path = better_together.edit_personal_oauth_application_path(application, locale:)
    expect(response).to redirect_to(member_path)

    follow_redirect!
    expect(response.body).to include(edit_path)
    expect(response.body).not_to include('/host/oauth_applications')

    get edit_path
    expect(form_action).to eq(member_path)

    patch member_path, params: { oauth_application: { name: 'Renamed' } }
    expect(response).to redirect_to(edit_path)
    expect(application.reload.name).to eq('Renamed')

    delete member_path
    expect(response).to redirect_to(collection_path)
    expect(BetterTogether::OauthApplication.where(id: application.id)).to be_empty
  end

  it 'refuses admin and mcp_access on the web create route' do
    expect do
      post collection_path, params: { oauth_application: attributes.merge(scopes: %w[admin mcp_access]) }
    end.not_to change(BetterTogether::OauthApplication, :count)

    expect(response).to have_http_status(:unprocessable_content)
  end

  it 'refuses admin and mcp_access on the API create route' do
    headers = { 'Authorization' => "Bearer #{api_sign_in_and_get_token(user)}",
                'Content-Type' => 'application/json', 'Accept' => 'application/json' }

    expect do
      post '/api/oauth_applications',
           params: { oauth_application: attributes.merge(scopes: 'admin mcp_access') }.to_json, headers:
    end.not_to change(BetterTogether::OauthApplication, :count)

    expect(response).to have_http_status(:unprocessable_content)
  end

  it 'keeps the host form on the host route and offers managers every scope', :as_platform_manager do
    get better_together.new_oauth_application_path(locale:)
    expect(form_action).to eq(better_together.oauth_applications_path(locale:))
    expect(offered).to match_array(BetterTogether::OauthApplication.available_scopes.map(&:to_s))

    post form_action, params: { oauth_application: attributes.merge(name: 'Host App') }
    application = BetterTogether::OauthApplication.find_by!(name: 'Host App')
    expect(response).to redirect_to(better_together.oauth_application_path(application, locale:))
  end
end
