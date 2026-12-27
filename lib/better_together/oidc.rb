# frozen_string_literal: true

module BetterTogether
  # Shared pieces of the platform's OpenID Connect provider.
  module Oidc
    SIGNED_IN_AT = 'better_together_signed_in_at'
    SIGN_IN_PROMPTS = %w[login select_account].freeze
    # How this session signed in (RFC 8176 names): the session key, and the request key that sets it.
    METHODS = 'better_together_sign_in_methods'
    METHODS_ENV = 'better_together.sign_in_methods'

    # The authorize address to return to after signing in: a sign-in made now already satisfies these.
    def self.after_fresh_sign_in(url)
      path, query = url.to_s.split('?', 2)
      params = Rack::Utils.parse_query(query).except('max_age')
      prompt = params['prompt'].to_s.split - SIGN_IN_PROMPTS
      params['prompt'] = prompt.join(' ')
      params.delete('prompt') if prompt.empty?
      "#{path}?#{params.to_query}"
    end

    # Remember-me restores a session without the person signing in; token strategies (JWT) store no session.
    def self.record_sign_in(user, auth)
      return unless user.respond_to?(:current_sign_in_at) && user.persisted?

      strategy = auth.winning_strategy
      return if strategy && (strategy.instance_of?(::Devise::Strategies::Rememberable) || !strategy.store?)

      auth.raw_session[SIGNED_IN_AT] = Time.current.to_i
      auth.raw_session[METHODS] = sign_in_methods(auth)
    end

    # Only what is known for certain; a sign-in made some other way records nothing.
    def self.sign_in_methods(auth)
      auth.env[METHODS_ENV] || (['pwd'] if auth.winning_strategy.instance_of?(::Devise::Strategies::DatabaseAuthenticatable))
    end
  end
end
