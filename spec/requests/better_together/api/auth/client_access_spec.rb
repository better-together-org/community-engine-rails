# frozen_string_literal: true

require 'rails_helper'

# What API clients such as community-engine-vue send, with CSRF protection on as it is in production.
RSpec.describe 'API client access without a CSRF token', :no_auth do
  let(:password) { 'SecureTest123!@#' }
  let(:new_password) { 'AnotherTest456!@#' }
  let(:user) { create(:better_together_user, :confirmed, password:) }
  let(:headers) { { 'Content-Type' => 'application/vnd.api+json', 'Accept' => 'application/json, text/plain, */*' } }
  let(:agreements) { { privacy_policy_agreement: '1', terms_of_service_agreement: '1', code_of_conduct_agreement: '1' } }
  let(:new_account) do
    { email: 'vue-signup@example.test', password:, person_attributes: { name: 'Vue Person', description: 'Hello' } }
  end

  around do |example|
    was = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    example.run
    ActionController::Base.allow_forgery_protection = was
  end

  def send_json(verb, path, body, extra = {})
    public_send(verb, path, params: body.to_json, headers: headers.merge(extra))
  end

  def bearer
    send_json(:post, '/api/auth/sign-in', { user: { email: user.email, password: } })
    { 'Authorization' => response.headers['Authorization'] }
  end

  it 'signs in, reads your profile and signs out', :aggregate_failures do
    token = bearer
    get '/api/v1/people/me', headers: headers.merge(token)
    expect(response).to have_http_status(:ok)

    delete '/api/auth/sign-out', headers: headers.merge(token)
    expect(response).to have_http_status(:ok)

    get '/api/v1/people/me', headers: headers.merge(token)
    expect(response).to have_http_status(:unauthorized)
  end

  it 'registers an account', :aggregate_failures do
    send_json(:post, '/api/auth/sign-up', { user: new_account }.merge(agreements))

    expect(response).to have_http_status(:created), response.body
    expect(BetterTogether.user_class.find_by(email: new_account[:email])).to be_present
  end

  it 'refuses sign-up without an invitation on an invitation-only platform', :aggregate_failures do
    BetterTogether::Platform.find_by(host: true).update!(requires_invitation: true)

    send_json(:post, '/api/auth/sign-up', { user: new_account }.merge(agreements))
    expect(response).to have_http_status(:forbidden), response.body
    send_json(:post, '/api/auth/sign-up', { user: new_account.merge(invitation_code: 'nope') }.merge(agreements))
    expect(response).to have_http_status(:forbidden), response.body
    expect(BetterTogether.user_class.find_by(email: new_account[:email])).to be_nil
  end

  it 'registers with an invitation code sent inside user' do
    platform = BetterTogether::Platform.find_by(host: true)
    platform.update!(requires_invitation: true)
    invitation = create(:better_together_community_invitation, invitable: platform.community,
                                                               invitee: nil, invitee_email: new_account[:email])

    send_json(:post, '/api/auth/sign-up', { user: new_account.merge(invitation_code: invitation.token) }.merge(agreements))

    expect(response).to have_http_status(:created), response.body
  end

  it 'resends a confirmation and requests and completes a password reset', :aggregate_failures do
    send_json(:post, '/api/auth/confirmation', { user: { email: user.email } })
    expect(response).to have_http_status(:ok), response.body

    send_json(:post, '/api/auth/password', { user: { email: user.email } })
    expect(response).to have_http_status(:ok), response.body

    reset_password_token = user.reload.send(:set_reset_password_token) # the requests above changed the record
    send_json(:put, '/api/auth/password', { user: { reset_password_token:, password: new_password } })
    expect(response).to be_successful, response.body
    expect(user.reload.valid_password?(new_password)).to be(true)
  end

  it 'registers an OAuth application whose secret gets a token, then removes it', :aggregate_failures do
    token = bearer
    application = { name: 'Sync', scopes: 'read', redirect_uri: 'https://app.example.com/callback' }
    send_json(:post, '/api/oauth_applications', { oauth_application: application }, token)
    expect(response).to have_http_status(:created), response.body
    created = JSON.parse(response.body).fetch('application')

    send_json(:patch, "/api/oauth_applications/#{created['id']}", { oauth_application: { name: 'Renamed' } }, token)
    expect(response).to have_http_status(:ok), response.body

    post '/api/oauth/token', params: { grant_type: 'client_credentials', client_id: created['uid'],
                                       client_secret: created['secret'], scope: 'read' }
    expect(response).to have_http_status(:ok), response.body

    delete "/api/oauth_applications/#{created['id']}", headers: headers.merge(token)
    expect(response).to have_http_status(:no_content)
  end

  it 'still needs the CSRF token for a body a cross-site form could send', :aggregate_failures, :skip_api_contract do
    expect { post '/api/auth/sign-up', params: { user: new_account }.merge(agreements) }
      .to raise_error(ActionController::InvalidAuthenticityToken)
    expect { post '/api/auth/password', params: { user: { email: user.email } } }
      .to raise_error(ActionController::InvalidAuthenticityToken)
  end

  it 'does not let a browser session register OAuth applications without the CSRF token', :skip_api_contract do
    sign_in user
    body = { oauth_application: { name: 'Forged', redirect_uri: 'https://attacker.example/cb', scopes: 'read' } }

    expect { send_json(:post, '/api/oauth_applications', body) }.to raise_error(ActionController::InvalidAuthenticityToken)
  end

  it "accepts a browser form that carries the platform's CSRF token", :skip_api_contract do
    get '/en/users/password/new'
    csrf = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')['content']

    post '/api/auth/password', params: { user: { email: user.email } },
                               headers: { 'X-CSRF-Token' => csrf, 'Accept' => 'application/json' }

    expect(response).to have_http_status(:ok), response.body
  end
end
