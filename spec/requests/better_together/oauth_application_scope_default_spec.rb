# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'OAuth application limits', :no_auth do
  let(:member) { create(:better_together_user, :confirmed).person }
  let(:application) { create(:better_together_oauth_application, owner: member, scopes: '') }

  def token_for(app, scope)
    post "#{BetterTogether.route_scope_path}/api/oauth/token",
         params: { grant_type: 'client_credentials', client_id: app.uid, client_secret: app.plaintext_secret, scope: }
    JSON.parse(response.body)
  end

  def introspect(token, caller_app)
    post "#{BetterTogether.route_scope_path}/api/oauth/introspect",
         params: { token:, client_id: caller_app.uid, client_secret: caller_app.plaintext_secret }
    JSON.parse(response.body)
  end

  it 'limits an application saved without scopes to the default ones' do
    expect(application.scopes.to_a).to eq(Doorkeeper.config.default_scopes.to_a)
    expect(token_for(application, 'admin mcp_access')).not_to have_key('access_token')
    expect(token_for(application, 'read')).to have_key('access_token')
  end

  it 'tells an application about its own tokens only' do
    other = create(:better_together_oauth_application, owner: member)
    token = token_for(application, 'read')['access_token']

    expect(introspect(token, application)['active']).to be(true)
    expect(introspect(token, other)['active']).not_to be(true)
  end
end
