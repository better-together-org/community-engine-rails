# frozen_string_literal: true

# Sets up a provider platform and a client, and builds the consent screen's address.
module OidcConsentHelpers
  def oidc_consent_path(locale:)
    platform = BetterTogether::Platform.find_by(host: true)
    platform.update!(identity_provider_enabled: true)
    owner = find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager)
    accept_outstanding_agreements
    client = create(:better_together_oauth_application, name: 'Partner app', owner: owner.person, platform:,
                                                        redirect_uri: 'https://client.example.test/callback',
                                                        scopes: 'openid email profile')
    # A manager's client is trusted and skips the screen; without the membership it asks.
    BetterTogether::PersonPlatformMembership.where(member: owner.person).destroy_all
    query = { response_type: 'code', client_id: client.uid, redirect_uri: client.redirect_uri, locale:,
              scope: 'openid email profile', state: 'st', nonce: 'n-1', code_challenge: 'a' * 43,
              code_challenge_method: 'S256' }
    "#{BetterTogether.route_scope_path}/api/oauth/authorize?#{query.to_query}"
  end

  private

  # Only an account that has accepted the required agreements reaches the consent screen.
  def accept_outstanding_agreements
    BetterTogether::User.find_each do |user|
      BetterTogether::ChecksRequiredAgreements.unaccepted_required_agreements(user.person).each do |agreement|
        create(:better_together_agreement_participant, agreement:, participant: user.person, person: user.person,
                                                       accepted_at: Time.current)
      end
    end
  end
end

RSpec.configure { |config| config.include OidcConsentHelpers }
