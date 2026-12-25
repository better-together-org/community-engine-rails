# frozen_string_literal: true

module BetterTogether
  module Oidc
    # Daily: rotates signing keys past their age and retires long-superseded ones.
    class SigningKeyMaintenanceJob < ApplicationJob
      queue_as :maintenance

      def perform
        each_safely(OidcSigningKey.due_for_rotation.includes(:platform)) do |key|
          OidcSigningKey.rotate!(key.platform) if key.platform.identity_provider_available?
        end
        each_safely(OidcSigningKey.due_for_retirement, &:retire!)
      end

      private

      # One platform's failing key must not stop the others from being rotated or erased.
      def each_safely(keys)
        keys.find_each do |key|
          yield key
        rescue StandardError => e
          Rails.error.report(e, handled: true, context: { oidc_signing_key_id: key.id, platform_id: key.platform_id })
        end
      end
    end
  end
end
