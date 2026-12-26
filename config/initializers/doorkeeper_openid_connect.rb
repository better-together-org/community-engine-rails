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

  # The sign-in time of the session that approved the request, kept with its code and tokens.
  auth_time_from_access_token do |access_token|
    access_token.try(:auth_time)
  end

  # max_age is judged on this session's sign-in, not on the account's latest one elsewhere.
  auth_time_from_session do |session, _request|
    session[BetterTogether::Oidc::SIGNED_IN_AT]
  end

  subject do |user, _application|
    user.id
  end

  reauthenticate_resource_owner do |user, return_to|
    # Without this a short max_age, or prompt=login, would ask for a second sign-in on return.
    session[:user_return_to] = BetterTogether::Oidc.after_fresh_sign_in(return_to)
    sign_out(user)
    redirect_to BetterTogether::Engine.routes.url_helpers.new_user_session_path(locale: I18n.locale)
  end

  # There is one account per browser session, so there is nothing to choose between.
  select_account_for_resource_owner do |_user, _return_to|
    raise Doorkeeper::OpenidConnect::Errors::AccountSelectionRequired
  end

  claims do
    # Blocks, not &:method: generators are called with the user, the scopes and the token.
    claim :email, scope: :email do |user| # rubocop:disable Style/SymbolProc
      user.email
    end

    claim :email_verified, scope: :email do |user| # rubocop:disable Style/SymbolProc
      user.confirmed?
    end

    claim :name, scope: :profile do |user|
      user.person&.name
    end

    claim :preferred_username, scope: :profile do |user|
      user.person&.identifier
    end
  end
end
