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

      form_action_source(URI.parse(pre_auth.redirect_uri))
    rescue URI::InvalidURIError
      "'self'"
    end

    # CSP host sources cannot name an IPv6 address or a host with an underscore, so those (and app schemes)
    # are allowed by scheme.
    def form_action_source(uri)
      host = uri.host.to_s
      return "#{uri.scheme}:" unless %w[http https].include?(uri.scheme) && host.match?(/\A[a-z0-9.-]+\z/i)

      "#{uri.scheme}://#{host}:#{uri.port}"
    end
  end
end
