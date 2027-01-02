# frozen_string_literal: true

module BetterTogether
  module Api
    module Doorkeeper
      # Wrapper around Doorkeeper's authorization endpoint for the engine API namespace.
      #
      # This enables the `authorization_code` grant flow at `/api/oauth/authorize`.
      class AuthorizationsController < ::Doorkeeper::AuthorizationsController
        # Runs after Doorkeeper has authenticated the person and before any code is issued.
        prepend_before_action :stamp_auth_time, only: %i[new create]
        include BetterTogether::Oidc::SignedOutPrompt

        layout 'better_together/consent'
        helper_method :current_resource_owner

        # Doorkeeper's controller does not run CE's locale handling.
        prepend_around_action :with_request_locale
        before_action :refuse_ineligible_identity_request, only: %i[new create]
        include BetterTogether::RequiresSecondFactorEnrolment

        AUTHORIZE_PARAMS = %i[client_id redirect_uri response_type response_mode scope state nonce code_challenge
                              code_challenge_method prompt max_age].freeze

        private

        # The OpenID Connect gem honours prompt and max_age only on Doorkeeper's default controller path.
        def authorization_request_on_authorize_endpoint?
          action_name == 'new' && pre_auth.authorizable?
        end

        def with_request_locale(&)
          wanted = params[:locale] || session[:locale] || warden.user(:user)&.person&.locale
          locale = I18n.available_locales.map(&:to_s).include?(wanted.to_s) ? wanted : I18n.default_locale
          I18n.with_locale(locale, &)
        end

        # One account per browser session, so it is the selection. Some apps always ask.
        def select_account_for_oidc_resource_owner(_owner); end

        # Overwrites anything the client sent under this name.
        def stamp_auth_time
          params[:auth_time] = session[BetterTogether::Oidc::SIGNED_IN_AT]
          params[:sign_in_methods] = Array(session[BetterTogether::Oidc::METHODS]).join(' ').presence
        end

        # Doorkeeper asks every time once custom token attributes exist; keep skipping an approved app.
        def can_authorize_response?
          pre_auth.client.application.confidential? && matching_token?
        end

        def refuse_ineligible_identity_request
          return if performed?

          reason = identity_request? ? identity_refusal(current_resource_owner) : unregistered_refusal
          redirect_refused(reason) if reason
        end

        # A client that never registered for sign-in is refused by Doorkeeper's scope check, which raises.
        # The person gets the refusal page instead. A silent request is still left to Doorkeeper.
        def unregistered_refusal
          return if params[:prompt].to_s == 'none'
          return unless params[:scope].to_s.split.intersect?(BetterTogether::OauthApplication::IDENTITY_SCOPES)

          client = BetterTogether::OauthApplication.find_by(uid: params[:client_id].to_s)
          :not_registered if client && !client.scopes.to_a.intersect?(BetterTogether::OauthApplication::IDENTITY_SCOPES)
        end

        # prompt=consent renders inside authentication, so eligibility is decided before the prompt is.
        def handle_oidc_prompt_param!(owner)
          refuse_silent_request_owing_a_factor(owner)
          reason = owner && identity_request? && identity_refusal(owner)
          return super unless reason

          # A silent request must be answered to the client, never with a page.
          raise ::Doorkeeper::OpenidConnect::Errors::InteractionRequired if params[:prompt].to_s == 'none'

          redirect_refused(reason)
        end

        # A silent request cannot be sent to the setup page.
        def refuse_silent_request_owing_a_factor(owner)
          return unless owner && params[:prompt].to_s == 'none' && second_factor_enrolment_due?

          raise ::Doorkeeper::OpenidConnect::Errors::InteractionRequired
        end

        def identity_refusal(user)
          BetterTogether::Oidc::Eligibility.refusal(
            user:, application: pre_auth.client.application, platform: ::Current.platform
          )
        end

        def identity_request?
          pre_auth.authorizable? && pre_auth.scopes.to_a.intersect?(BetterTogether::OauthApplication::IDENTITY_SCOPES)
        end

        def redirect_refused(reason)
          routes = BetterTogether::Engine.routes.url_helpers
          return redirect_to(routes.oidc_refusal_path(locale: I18n.locale, reason:)) unless reason == :agreements

          # Accepting the outstanding agreements brings the person back to this request.
          redirect_to routes.agreements_status_path(locale: I18n.locale, return_to: authorize_return_path)
        end

        # A GET address of this request, also when the person had already pressed Allow.
        def authorize_return_path
          "#{request.path}?#{params.permit(*AUTHORIZE_PARAMS).to_h.to_query}"
        end
      end
    end
  end
end
