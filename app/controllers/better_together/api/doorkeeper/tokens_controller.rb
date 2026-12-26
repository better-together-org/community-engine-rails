# frozen_string_literal: true

module BetterTogether
  module Api
    module Doorkeeper
      # Wrapper for Doorkeeper's TokensController within the engine + API namespace
      # Required because use_doorkeeper inside `namespace :api` in engine routes
      # looks for BetterTogether::Api::Doorkeeper::TokensController
      class TokensController < ::Doorkeeper::TokensController
        def create
          return super unless refused_identity_credential?

          render json: { error: 'invalid_grant' }, status: :bad_request
        end

        private

        # A code or refresh token is only honoured while its person may still sign in.
        def refused_identity_credential?
          credential = presented_credential
          return false unless credential&.scopes.to_a.intersect?(BetterTogether::OauthApplication::IDENTITY_SCOPES)

          user = BetterTogether.user_class.find_by(id: credential.resource_owner_id)
          # Nothing is revoked here: the client is not authenticated yet and some refusals are temporary.
          BetterTogether::Oidc::Eligibility.refusal(
            user:, application: credential.application, platform: ::Current.platform
          ).present?
        end

        def presented_credential
          case params[:grant_type]
          when 'authorization_code' then BetterTogether::OauthAccessGrant.by_token(params[:code].to_s)
          when 'refresh_token' then BetterTogether::OauthAccessToken.by_refresh_token(params[:refresh_token].to_s)
          end
        end
      end
    end
  end
end
