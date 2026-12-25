# frozen_string_literal: true

module BetterTogether
  # Whether a platform acts as an OpenID Connect provider, and as which issuer.
  module PlatformIdentityProvision
    extend ActiveSupport::Concern

    # Off until a manager turns it on, and never without encryption keys for the signing key.
    def identity_provider_available?
      identity_provider_enabled? && local_hosted? && identity_provider_encryption_configured?
    end

    def identity_provider_encryption_configured?
      config = ActiveRecord::Encryption.config
      config.has_primary_key? && config.has_key_derivation_salt?
    end

    def oidc_issuer
      resolved_host_url.to_s.chomp('/')
    end
  end
end
