# frozen_string_literal: true

module BetterTogether
  # Whether a platform acts as an OpenID Connect provider, and as which issuer.
  module PlatformIdentityProvision
    extend ActiveSupport::Concern

    included do
      has_many :oidc_signing_keys, class_name: 'BetterTogether::OidcSigningKey', dependent: :delete_all,
                                   inverse_of: :platform
    end

    # Off until a manager turns it on, and never without encryption keys for the signing key.
    def identity_provider_available?
      identity_provider_enabled? && local_hosted? && identity_provider_encryption_configured?
    end

    def identity_provider_encryption_configured?
      config = ActiveRecord::Encryption.config
      # These predicates return the key material itself, so reduce them to booleans.
      config.has_primary_key?.present? && config.has_key_derivation_salt?.present?
    end

    def oidc_issuer
      resolved_host_url.to_s.chomp('/')
    end
  end
end
