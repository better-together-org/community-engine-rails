# frozen_string_literal: true

module BetterTogether
  # CE's `form-action 'self'` also covers the redirect that follows the consent form, so the consent page adds
  # the application's registered redirect URI, for that response only.
  module DoorkeeperConsent
    extend ActiveSupport::Concern

    included do
      helper BetterTogether::DoorkeeperRouteHelper

      content_security_policy do |policy|
        sources = policy.directives['form-action']
        policy.form_action(*sources, -> { consent_redirect_source }) if sources
      end
    end

    private

    # Doorkeeper has matched the URI against the application's registration once the request is authorizable.
    def consent_redirect_source
      return "'self'" unless pre_auth.authorizable?

      uri = URI.parse(pre_auth.redirect_uri)
      return "#{uri.scheme}:" unless %w[http https].include?(uri.scheme)

      uri.host.to_s.match?(/\A[a-z0-9.\-\[\]:]+\z/i) ? "#{uri.scheme}://#{uri.host}:#{uri.port}" : "'self'"
    rescue URI::InvalidURIError
      "'self'"
    end
  end
end
