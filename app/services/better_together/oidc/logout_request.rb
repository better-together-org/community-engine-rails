# frozen_string_literal: true

module BetterTogether
  module Oidc
    # An app's request to sign the person out (OpenID Connect RP-Initiated Logout 1.0).
    class LogoutRequest
      PARAMS = %w[id_token_hint client_id post_logout_redirect_uri state].freeze

      def initialize(params, platform)
        @params = params.to_h.stringify_keys.slice(*PARAMS)
        @platform = platform
      end

      # The sign-in client asking, when it is known and belongs to this platform.
      def client
        return @client if defined?(@client)

        @client = find_client
      end

      # Only an address the client has registered, matched exactly, is ever returned.
      def return_uri
        wanted = @params['post_logout_redirect_uri'].to_s
        return unless client&.valid_post_logout_redirect_uri?(wanted)

        with_state(wanted)
      end

      private

      def find_client
        uid = @params['id_token_hint'].present? ? hinted_client_id : @params['client_id']
        return if uid.blank? || (@params['client_id'].present? && @params['client_id'] != uid)

        found = BetterTogether::OauthApplication.find_by(uid: uid.to_s)
        found if found && sign_in_client_here?(found)
      end

      def sign_in_client_here?(application)
        application.usable_on?(@platform) &&
          application.scopes.to_a.intersect?(BetterTogether::OauthApplication::IDENTITY_SCOPES)
      end

      # An ID token this platform signed. An expired one still says which app is asking.
      def hinted_client_id
        keys = BetterTogether::OidcSigningKey.for_platform(@platform).published.map(&:public_jwk)
        payload, = ::JWT.decode(@params['id_token_hint'].to_s, nil, true,
                                algorithms: [BetterTogether::OidcSigningKey::ALGORITHM], jwks: { keys: },
                                iss: @platform.oidc_issuer, verify_iss: true, verify_expiration: false)
        Array(payload['aud']).first
      rescue ::JWT::DecodeError
        nil
      end

      def with_state(address)
        return address if @params['state'].blank?

        url = URI.parse(address)
        url.query = [url.query, { state: @params['state'] }.to_query].compact.join('&')
        url.to_s
      end
    end
  end
end
