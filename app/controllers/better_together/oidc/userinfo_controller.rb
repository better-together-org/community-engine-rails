# frozen_string_literal: true

module BetterTogether
  module Oidc
    # GET /api/oauth/userinfo: claims about the person an access token was issued for.
    class UserinfoController < ActionController::API
      include ::Doorkeeper::Rails::Helpers

      rescue_from ::Doorkeeper::Errors::DoorkeeperError, with: :invalid_token

      before_action -> { doorkeeper_authorize! :openid }

      def show
        user = BetterTogether.user_class.find_by(id: doorkeeper_token.resource_owner_id)
        return invalid_token if refused?(user)

        render json: ::Doorkeeper::OpenidConnect::UserInfo.new(doorkeeper_token)
      end

      private

      def refused?(user)
        Eligibility.refusal(user:, application: doorkeeper_token.application, platform: Current.platform).present?
      end

      def invalid_token(_error = nil)
        response.headers['WWW-Authenticate'] = 'Bearer error="invalid_token"'
        render json: { error: 'invalid_token' }, status: :unauthorized
      end
    end
  end
end
