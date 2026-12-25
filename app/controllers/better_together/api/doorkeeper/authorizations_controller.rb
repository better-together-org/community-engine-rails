# frozen_string_literal: true

module BetterTogether
  module Api
    module Doorkeeper
      # Wrapper around Doorkeeper's authorization endpoint for the engine API namespace.
      #
      # This enables the `authorization_code` grant flow at `/api/oauth/authorize`.
      class AuthorizationsController < ::Doorkeeper::AuthorizationsController
        # Runs after Doorkeeper has authenticated the person and before any code is issued.
        before_action :refuse_ineligible_identity_request, only: %i[new create]

        private

        def refuse_ineligible_identity_request
          return if performed? || !identity_request?

          reason = BetterTogether::Oidc::Eligibility.refusal(
            user: current_resource_owner, application: pre_auth.client.application, platform: ::Current.platform
          )
          redirect_refused(reason) if reason
        end

        def identity_request?
          pre_auth.authorizable? && pre_auth.scopes.to_a.intersect?(BetterTogether::OauthApplication::IDENTITY_SCOPES)
        end

        def redirect_refused(reason)
          routes = BetterTogether::Engine.routes.url_helpers
          return redirect_to(routes.oidc_refusal_path(locale: I18n.locale, reason:)) unless reason == :agreements

          # Accepting the outstanding agreements brings the person back to this request.
          session[:user_return_to] = request.fullpath
          redirect_to routes.agreements_status_path(locale: I18n.locale)
        end
      end
    end
  end
end
