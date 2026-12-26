# frozen_string_literal: true

# bt base path
# rubocop:disable-next Metrics/BlockLength
scope path: BetterTogether.route_scope_path do
  # API Authentication routes (no locale requirement)
  # These routes handle JWT token generation and don't need localization
  namespace :api do
    # OAuth2 endpoints (Doorkeeper): /api/oauth/token, /api/oauth/authorize, /api/oauth/revoke.
    use_doorkeeper do
      # Skip Doorkeeper's application-management UIs; we use our own application management.
      # Keep `:authorizations` enabled to support the authorization_code grant flow.
      skip_controllers :applications, :authorized_applications
    end

    defaults format: :json do
      devise_for :users,
                 class_name: BetterTogether.user_class.to_s,
                 skip: %i[unlocks omniauth_callbacks],
                 path: 'auth',
                 path_names: {
                   sign_in: 'sign-in',
                   sign_out: 'sign-out',
                   registration: 'sign-up'
                 },
                 controllers: {
                   sessions: 'better_together/api/auth/sessions',
                   registrations: 'better_together/api/auth/registrations',
                   passwords: 'better_together/api/auth/passwords',
                   confirmations: 'better_together/api/auth/confirmations'
                 }

      # OpenID Connect userinfo
      match 'oauth/userinfo', to: '/better_together/oidc/userinfo#show', via: %i[get post], as: :oidc_userinfo

      # OpenID Connect RP-initiated logout
      scope 'oauth/end_session', controller: '/better_together/oidc/end_sessions', format: false do
        get '/', action: :show, as: :oidc_end_session, defaults: { format: :html }
        post '/', action: :create, defaults: { format: :html }
        delete '/', action: :destroy, defaults: { format: :html }
      end

      # OAuth application management (custom controller)
      resources :oauth_applications, controller: 'oauth/applications',
                                     only: %i[index show create update destroy]

      # Version 1 JSON API endpoints (resources, collections, etc.)
      draw :api_v1

      # API documentation endpoints (e.g., OpenAPI / Swagger UI)
      draw :api_docs
    end
  end
end
