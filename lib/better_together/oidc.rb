# frozen_string_literal: true

module BetterTogether
  # Shared pieces of the platform's OpenID Connect provider.
  module Oidc
    SIGNED_IN_AT = 'better_together_signed_in_at'

    # Remember-me restores a session without the person signing in; token strategies (JWT) store no session.
    def self.record_sign_in(user, auth)
      return unless user.respond_to?(:current_sign_in_at) && user.persisted?

      strategy = auth.winning_strategy
      return if strategy && (strategy.instance_of?(::Devise::Strategies::Rememberable) || !strategy.store?)

      auth.raw_session[SIGNED_IN_AT] = Time.current.to_i
    end
  end
end
