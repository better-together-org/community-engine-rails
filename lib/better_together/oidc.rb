# frozen_string_literal: true

module BetterTogether
  # Shared pieces of the platform's OpenID Connect provider.
  module Oidc
    SIGNED_IN_AT = 'better_together_signed_in_at'

    # A remember-me cookie restores a session without the person signing in again, so it does not count.
    def self.record_sign_in(user, auth)
      return unless user.respond_to?(:current_sign_in_at) && user.persisted?
      return if auth.winning_strategy.instance_of?(::Devise::Strategies::Rememberable)

      now = Time.current
      auth.raw_session[SIGNED_IN_AT] = now.to_i
      user.update_column(:current_sign_in_at, now) # rubocop:disable Rails/SkipsModelValidations
    end
  end
end
