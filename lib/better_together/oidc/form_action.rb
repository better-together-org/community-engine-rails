# frozen_string_literal: true

module BetterTogether
  module Oidc
    # Chrome applies form-action to the redirects after a form post. A page whose form leads to an
    # authorize request therefore has to allow that client's registered redirect origin.
    module FormAction
      LOGOUT_RETURN = 'better_together.oidc_logout_return'
      SIGN_IN_ADDRESSES = 'better_together.sign_in_addresses'

      def self.sources(controller)
        # A response with no controller hands the request itself to the policy.
        request = controller.respond_to?(:request) ? controller.request : controller
        return [] unless request.get? || request.post?

        authorize_urls(request).filter_map { |url| origin_for(url) }
                               .push(logout_origin(request), *provider_origins(request)).compact.uniq
      rescue StandardError => e
        Rails.logger.warn("OIDC form-action source skipped: #{e.class}")
        []
      end

      def self.authorize_urls(request)
        [request.fullpath, request.params['return_to'], request.session['user_return_to']]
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

      # Set while the page draws its sign-in buttons: the providers offered on this domain.
      def self.provider_origins(request)
        Array(request.env[SIGN_IN_ADDRESSES]).filter_map { |address| web_origin(address) }
      end

      # One unreadable address is skipped, so it cannot take the others with it.
      def self.web_origin(address)
        uri = URI.parse(address.to_s)
        origin_of(uri) if uri.is_a?(URI::HTTP) && uri.host
      rescue URI::InvalidURIError
        nil
      end

      def self.registered?(redirect_uri, client)
        ::Doorkeeper::OAuth::Helpers::URIChecker.valid_for_authorization?(redirect_uri, client.redirect_uri)
      end

      def self.origin_of(uri)
        return "#{uri.scheme}:" unless uri.is_a?(URI::HTTP)

        "#{uri.scheme}://#{uri.host}#{":#{uri.port}" unless uri.port == uri.default_port}"
      end
    end
  end
end
