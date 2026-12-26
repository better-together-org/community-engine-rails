# frozen_string_literal: true

# A provider platform with one sign-in client, and the addresses of its screens.
module OidcClientHelpers
  def oidc_logout_client(redirect_origin: 'https://client.example.test')
    platform = BetterTogether::Platform.find_by(host: true)
    platform.update!(identity_provider_enabled: true)
    owner = find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager)
    accept_outstanding_agreements
    create(:better_together_oauth_application, name: 'Partner app', owner: owner.person, platform:, scopes: 'openid',
                                               redirect_uri: "#{redirect_origin}/callback",
                                               post_logout_redirect_uris: "#{redirect_origin}/oidc-signed-out")
  end

  def oidc_end_session_path(client, locale: I18n.default_locale)
    query = { client_id: client.uid, post_logout_redirect_uri: client.post_logout_redirect_uris.first, locale: }
    "#{BetterTogether.route_scope_path}/api/oauth/end_session?#{query.to_query}"
  end
end

RSpec.configure { |config| config.include OidcClientHelpers }
