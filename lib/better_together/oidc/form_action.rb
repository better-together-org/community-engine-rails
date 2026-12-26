# frozen_string_literal: true

module BetterTogether
  module Oidc
    # Chrome applies form-action to the redirects after a form post, so the policy has to allow where our
    # forms end up: a client's registered redirect origin, and the providers our sign-in buttons lead to.
    module FormAction
      LOGOUT_RETURN = 'better_together.oidc_logout_return'
      # A host name or IPv4 address only: a ";" or "," would break the header, and it cannot express IPv6.
      HOST = /\A[a-z0-9._-]+\z/i

      def self.sources(controller)
        # A response with no controller hands the request itself to the policy.
        request = controller.respond_to?(:request) ? controller.request : controller
        # Only a page needs this; data responses are left without session or provider lookups.
        return [] unless page_request?(request)

        authorize_urls(request).filter_map { |url| origin_for(url) }
                               .push(logout_origin(request), *provider_origins(request)).compact.uniq
      rescue StandardError => e
        Rails.logger.warn("OIDC form-action source skipped: #{e.class}")
        []
      end

      def self.page_request?(request)
        (request.get? || request.post?) && !(request.format&.json? || request.format&.xml?)
      end

      def self.authorize_urls(request)
        [request.fullpath, request.params['return_to'], remembered_return(request)]
      end

      # Reading an unloaded cookie session would send its cookie again on a response that never used it.
      def self.remembered_return(request)
        session = request.session
        session['user_return_to'] unless session.respond_to?(:loaded?) && !session.loaded?
      end

      # Only a redirect URI the named client has registered is ever allowed.
      def self.origin_for(url)
        path, query = url.to_s.split('?', 2)
        return unless path&.end_with?('/oauth/authorize') && query

        params = Rack::Utils.parse_query(query)
        client = BetterTogether::OauthApplication.find_by(uid: params['client_id'].to_s)
        redirect_uri = params['redirect_uri'].to_s
        return unless client && registered?(redirect_uri, client)

        origin_of(URI.parse(redirect_uri))
      end

      # Set by the sign-out page, which has already matched it against the app's registered addresses.
      def self.logout_origin(request)
        address = request.env[LOGOUT_RETURN]
        origin_of(URI.parse(address)) if address
      end

      # On every page: the browser keeps the policy of the page it first loaded, and Turbo and frames
      # bring the buttons in later. Cached briefly, as this runs for each response.
      def self.provider_origins(request)
        # Keyed by host name, so an unknown one does not look the host platform up on every response.
        Rails.cache.fetch(['better_together/sign_in_origins', request.host.to_s.downcase], expires_in: 1.minute) do
          domain = BetterTogether::OmniauthFullHost.domain_for(request.env)
          domain ? provider_addresses(domain).filter_map { |address| web_origin(address) } : []
        end
      rescue StandardError => e
        # A broken provider record must not take the client and sign-out sources with it.
        Rails.logger.warn("Sign-in form-action sources skipped: #{e.class}")
        []
      end

      def self.provider_addresses(domain)
        BetterTogether::User.omniauth_providers.flat_map { |key| addresses_for(key, domain) }
      end

      # Each provider on its own: a broken record must not take the other providers with it.
      def self.addresses_for(key, domain)
        provider = BetterTogether::IdentityProviders.find(key)
        return [] unless provider

        credentials = BetterTogether::IdentityProviderCredentials
        return credentials.choices(key, domain:).map(&:issuer) if provider.requires_issuer

        credentials.configured?(key, domain:) ? [provider.platform_url] : []
      rescue StandardError => e
        Rails.logger.warn("Sign-in form-action source for #{key} skipped: #{e.class}")
        []
      end

      # One unreadable address is skipped, so it cannot take the others with it.
      def self.web_origin(address)
        uri = URI.parse(address.to_s)
        origin_of(uri) if uri.is_a?(URI::HTTP)
      rescue URI::InvalidURIError
        nil
      end

      def self.registered?(redirect_uri, client)
        ::Doorkeeper::OAuth::Helpers::URIChecker.valid_for_authorization?(redirect_uri, client.redirect_uri)
      end

      def self.origin_of(uri)
        return "#{uri.scheme}:" unless uri.is_a?(URI::HTTP)
        return unless HOST.match?(uri.host.to_s)

        "#{uri.scheme}://#{uri.host}#{":#{uri.port}" unless uri.port == uri.default_port}"
      end
    end
  end
end
