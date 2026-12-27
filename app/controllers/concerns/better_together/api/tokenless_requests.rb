# frozen_string_literal: true

module BetterTogether
  module Api
    # Lets API clients, which hold no CSRF token, call endpoints a cross-site page cannot reach: a JSON body
    # needs a CORS preflight, and a page cannot set a Bearer header. Such a request runs with no cookies.
    module TokenlessRequests
      extend ActiveSupport::Concern

      JSON_TYPES = ['application/json', 'application/vnd.api+json'].freeze

      included do
        class_attribute :json_tokenless_actions, instance_writer: false, default: [].freeze
        class_attribute :bearer_tokenless, instance_writer: false, default: false
      end

      class_methods do
        # Anonymous actions that may be called with a JSON body and no CSRF token.
        def accepts_json_without_csrf(*actions)
          self.json_tokenless_actions = actions.map(&:to_s).freeze
        end

        # Actions authenticated by an Authorization header need no CSRF token.
        def accepts_bearer_without_csrf
          self.bearer_tokenless = true
        end
      end

      # Rails asks for this only when the token is missing or wrong.
      def forgery_protection_strategy
        return ActionController::RequestForgeryProtection::ProtectionMethods::NullSession if api_client_request?

        super
      end

      private

      def api_client_request?
        return true if bearer_tokenless && request.authorization.to_s.start_with?('Bearer ')

        json_tokenless_actions.include?(action_name) && JSON_TYPES.include?(request.media_type)
      end
    end
  end
end
