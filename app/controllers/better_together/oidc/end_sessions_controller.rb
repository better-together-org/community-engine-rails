# frozen_string_literal: true

module BetterTogether
  module Oidc
    # The provider's end-session endpoint. A person is only signed out after confirming here.
    class EndSessionsController < ApplicationController
      # An app's cross-site POST changes nothing: it is sent on to the confirmation page.
      skip_forgery_protection only: :create
      skip_before_action :check_platform_privacy
      # The address can carry an ID token.
      skip_third_party_tracking
      before_action :require_identity_provider

      def show
        return finish unless user_signed_in?

        @logout_request = logout_request
        # The browser checks the redirect after this form against the policy of this page.
        request.env[FormAction::LOGOUT_RETURN] = @logout_request.return_uri
      end

      def create
        # The cross-site request arrives without the session cookie; answering with a new one would sign the person out.
        request.session_options[:skip] = true
        redirect_to BetterTogether::Engine.routes.url_helpers.api_oidc_end_session_path(logout_params),
                    status: :see_other
      end

      def destroy
        return finish unless user_signed_in?

        revoke_client_tokens
        sign_out(:user)
        finish
      end

      private

      def require_identity_provider
        head :not_found unless ::Current.platform&.identity_provider_available?
      end

      def logout_params
        params.permit(*LogoutRequest::PARAMS).to_h
      end

      def logout_request
        LogoutRequest.new(logout_params, ::Current.platform)
      end

      def revoke_client_tokens
        client = logout_request.client
        return unless client

        Revocation.revoke!(user_id: current_user.id,
                           applications: BetterTogether::OauthApplication.where(id: client.id))
      end

      def finish
        return_uri = logout_request.return_uri
        return redirect_to(return_uri, allow_other_host: true, status: :see_other) if return_uri

        render :signed_out
      end
    end
  end
end
