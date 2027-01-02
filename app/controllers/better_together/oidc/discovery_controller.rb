# frozen_string_literal: true

module BetterTogether
  module Oidc
    # Public OpenID Connect metadata and key set of the platform serving the request.
    # Answers 404 unless that platform has turned the provider on.
    class DiscoveryController < ActionController::API
      # Read-only public documents; declared so any write action added here is protected.
      include ActionController::RequestForgeryProtection

      protect_from_forgery with: :exception
      CLAIMS = %w[sub iss aud exp iat nonce auth_time amr acr email email_verified name preferred_username].freeze
      ENDPOINTS = {
        jwks_uri: :oidc_jwks_path, authorization_endpoint: :api_oauth_authorization_path,
        token_endpoint: :api_oauth_token_path, revocation_endpoint: :api_oauth_revoke_path,
        userinfo_endpoint: :api_oidc_userinfo_path, end_session_endpoint: :api_oidc_end_session_path
      }.freeze

      before_action :require_identity_provider

      # GET /.well-known/openid-configuration
      def configuration
        expires_in 5.minutes, public: true
        render json: provider_metadata
      end

      # GET /.well-known/jwks.json
      def jwks
        OidcSigningKey.current_for!(platform)
        expires_in 5.minutes, public: true
        render json: { keys: OidcSigningKey.for_platform(platform).published.map(&:public_jwk) }
      end

      private

      def platform
        Current.platform
      end

      def require_identity_provider
        head :not_found unless platform&.identity_provider_available?
      end

      def provider_metadata
        { issuer: platform.oidc_issuer, **endpoints, **protocol_support }
      end

      def endpoints
        ENDPOINTS.transform_values { |route| issuer_url(better_together.public_send(route)) }
      end

      def protocol_support
        {
          scopes_supported: BetterTogether::OauthApplication::IDENTITY_SCOPES,
          claims_supported: CLAIMS,
          response_types_supported: ['code'],
          grant_types_supported: %w[authorization_code refresh_token],
          subject_types_supported: ['public'],
          id_token_signing_alg_values_supported: [OidcSigningKey::ALGORITHM],
          code_challenge_methods_supported: ['S256'],
          token_endpoint_auth_methods_supported: %w[client_secret_basic client_secret_post]
        }
      end

      def issuer_url(path)
        "#{platform.oidc_issuer}#{path}"
      end
    end
  end
end
