# frozen_string_literal: true

module BetterTogether
  module Oidc
    # ID token signed by the key of the client's platform, under that platform's issuer.
    class IdToken < ::Doorkeeper::OpenidConnect::IdToken
      def issuer
        platform.oidc_issuer
      end

      # amr and acr say how the session that approved this sign-in was signed in, when that is known.
      def claims
        methods = access_token.try(:sign_in_methods).to_s.split
        return super if methods.empty?

        super.merge(amr: methods, acr: methods.include?('mfa') ? 'mfa' : 'single')
      end

      def select_key
        jwk = BetterTogether::OidcSigningKey.current_for!(platform).jwk
        SigningKey.new(keypair: jwk.keypair, kid: jwk.kid, algorithm: BetterTogether::OidcSigningKey::ALGORITHM)
      end

      private

      def platform
        @platform ||= access_token.application.issuing_platform
      end
    end
  end
end
