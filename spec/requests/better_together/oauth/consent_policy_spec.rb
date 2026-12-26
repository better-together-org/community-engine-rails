# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'OAuth consent page content security policy', :as_user do
  let(:user) { BetterTogether::User.find_by!(email: 'user@example.test') }
  let(:application) do
    create(:better_together_oauth_application, owner: user.person, scopes: 'read',
                                               redirect_uri: 'https://app.example.com/callback')
  end

  def consent(redirect_uri)
    get '/api/oauth/authorize', params: { client_id: application.uid, redirect_uri:, response_type: 'code', scope: 'read',
                                          code_challenge: 'a' * 43, code_challenge_method: 'S256' }
    response.headers['Content-Security-Policy'][/form-action[^;]*/]
  end

  it 'allows the registered redirect origin' do
    expect(consent(application.redirect_uri)).to eq("form-action 'self' https://app.example.com:443")
  end

  it 'allows an IPv6 loopback callback by scheme, the only form a browser accepts' do
    application.update!(redirect_uri: 'https://[::1]:5000/callback')

    expect(consent(application.redirect_uri)).to eq("form-action 'self' https:")
  end

  it 'allows a callback host with an underscore by scheme' do
    application.update!(redirect_uri: 'https://my_app.example.com/callback')

    expect(consent(application.redirect_uri)).to eq("form-action 'self' https:")
  end

  it 'renders no consent page for a redirect URI that is not registered' do
    expect { consent('https://evil.example.net/callback') }.to raise_error(Doorkeeper::Errors::InvalidRedirectUri)
  end
end
