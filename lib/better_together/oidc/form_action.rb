# frozen_string_literal: true

module BetterTogether
  module Oidc
    # Chrome applies form-action to the redirects after a form post. A page whose form leads to an
    # authorize request therefore has to allow that client's registered redirect origin.
    module FormAction
      def self.sources(controller)
        # A response with no controller hands the request itself to the policy.
        request = controller.respond_to?(:request) ? controller.request : controller
        return [] unless request.get? || request.post?

        [request.fullpath, request.params['return_to'], request.session['user_return_to']]
          .filter_map { |url| origin_for(url) }.uniq
      rescue StandardError => e
        Rails.logger.warn("OIDC form-action source skipped: #{e.class}")
        []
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
