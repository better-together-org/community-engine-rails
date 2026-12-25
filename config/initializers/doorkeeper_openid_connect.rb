# frozen_string_literal: true

# ID tokens and claims for platforms acting as an OpenID Connect provider. The issuer and
# signing key follow the client's platform; see BetterTogether::Oidc::IdToken.
return unless defined?(Doorkeeper::OpenidConnect)

Doorkeeper::OpenidConnect.configure do # rubocop:disable Metrics/BlockLength
  issuer do |_resource_owner, application|
    (application&.issuing_platform || Current.platform).oidc_issuer
  end

  signing_key -> { BetterTogether::OidcSigningKey.current_for!(Current.platform).private_key }
  subject_types_supported [:public]
  id_token_class 'BetterTogether::Oidc::IdToken'
  open_id_request_class 'BetterTogether::OauthOpenidRequest'

  resource_owner_from_access_token do |access_token|
    BetterTogether.user_class.find_by(id: access_token.resource_owner_id)
  end

  auth_time_from_resource_owner do |user|
    user.try(:current_sign_in_at)
  end

  subject do |user, _application|
    user.id
  end

  reauthenticate_resource_owner do |user, return_to|
    session[:user_return_to] = return_to
    sign_out(user)
    redirect_to BetterTogether::Engine.routes.url_helpers.new_user_session_path(locale: I18n.locale)
  end

  claims do
    claim :email, scope: :email, &:email

    claim :email_verified, scope: :email, &:confirmed?

    claim :name, scope: :profile do |user|
      user.person&.name
    end

    claim :preferred_username, scope: :profile do |user|
      user.person&.identifier
    end
  end
end
