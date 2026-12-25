# frozen_string_literal: true

module BetterTogether
  module Oidc
    # Daily: rotates signing keys past their age and retires long-superseded ones.
    class SigningKeyMaintenanceJob < ApplicationJob
      queue_as :maintenance

      def perform
        OidcSigningKey.active.where(activated_at: ..OidcSigningKey::ROTATE_AFTER.ago).includes(:platform).find_each do |key|
          OidcSigningKey.rotate!(key.platform) if key.platform.identity_provider_available?
        end
        OidcSigningKey.retire_superseded!
      end
    end
  end
end
