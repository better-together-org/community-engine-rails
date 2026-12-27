# frozen_string_literal: true

require_dependency 'jsonapi/resource_controller'

module BetterTogether
  # Base API controller for JSONAPI endpoints
  module Api
    # Base controller for Better Together JSONAPI endpoints.
    # Provides authentication via Devise JWT, authorization via Pundit,
    # and standardized error handling for all API controllers.
    class ApplicationController < ::JSONAPI::ResourceController
      include Pundit::Authorization
      include Pundit::ResourceController
      include BetterTogether::Api::OauthAuthorization
      include BetterTogether::Api::LocaleScoping

      protect_from_forgery with: :exception, unless: -> { request.format.json? || request.format == Mime[:jsonapi] }

      # Ensure authentication by default (controllers can skip if needed)
      # Support both Devise JWT (scp: api_user) and Doorkeeper OAuth2 tokens.
      # devise_for :users inside namespace :api creates the :api_user Warden scope.
      before_action :authenticate_api_user!, unless: :oauth2_authenticated?
      prepend_before_action :enforce_agent_credential, if: :oauth2_authenticated?
      include BetterTogether::Api::SecondFactorEnrolmentGuard

      around_action :with_current_agent_context
      include BetterTogether::Api::ToManyWriteGuard
      include BetterTogether::Api::IdentityLinkGuard

      # Override JSONAPI's handle_exceptions to convert Pundit errors to 404
      def handle_exceptions(exception)
        case exception
        when Pundit::NotAuthorizedError
          # Return 404 instead of 403 for security (don't reveal resource existence)
          errors = [JSONAPI::Error.new(
            code: JSONAPI::RECORD_NOT_FOUND,
            status: :not_found,
            title: 'Record not found',
            detail: "The record identified by #{params[:id]} could not be found."
          )]
          response_document.add_result(JSONAPI::ErrorsOperationResult.new(404, errors), nil)
        else
          super
        end
      end

      private

      # Check if the current request is authenticated via OAuth2 token
      # @return [Boolean]
      def oauth2_authenticated?
        doorkeeper_token.present? && doorkeeper_token.accessible? && !sign_in_only_token? &&
          doorkeeper_token.application&.usable_on?(Current.platform) == true
      rescue StandardError
        false
      end

      # Override current_user to support both Devise and Doorkeeper authentication.
      # Devise JWT uses the :api_user scope (from namespace :api + devise_for :users),
      # so fall back to current_api_user when no Doorkeeper token is present.
      def current_user # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/AbcSize
        if agent_credential?
          token_actor&.active? ? token_actor.user : nil
        elsif oauth2_authenticated? && doorkeeper_token.resource_owner_id.present?
          @current_user ||= BetterTogether::User.find_by(id: doorkeeper_token.resource_owner_id)
        elsif oauth2_authenticated?
          # client_credentials flow: resolve user from application owner (Person)
          @current_user ||= doorkeeper_token.application&.owner&.user
        else
          current_api_user
        end
      end

      def agent_credential?
        oauth2_authenticated? && doorkeeper_token.application&.agent? == true
      end

      # Resolved from the bearer token only; nil for non-agent credentials.
      # Agent credentials never fall back to the owner path: a failure to
      # resolve leaves the actor nil and the request is denied.
      def token_actor
        return @token_actor if defined?(@token_actor)

        @token_actor = begin
          agent_credential? ? BetterTogether::Api::TokenActor.from_token(doorkeeper_token) : nil
        rescue StandardError => e
          Rails.logger.error("Agent credential resolution failed: #{e.class}")
          nil
        end
      end

      # Fail closed: an agent credential needs a live grant and scopes that
      # cover the request method, even where a controller declares no scopes.
      def enforce_agent_credential
        return unless agent_credential?

        return render_agent_forbidden unless token_actor&.active?
        return if self.class.required_scopes_for_action(action_name).any?
        return if token_actor.allows_http_method?(request.request_method)

        render_agent_forbidden
      end

      def render_agent_forbidden
        render json: { errors: [{ status: '403', title: 'Forbidden',
                                  detail: 'The agent credential has no active grant covering this request.' }] },
               status: :forbidden
      end

      # Pundit needs this method to get the current user for policy initialization
      # This method is called by Pundit to determine who to pass as the first argument to policies
      def pundit_user
        current_user
      end

      # Provide current person in JSONAPI context for resources that scope by participant
      # Resources can access this via options[:context][:current_person]
      # Merges with Pundit::ResourceController's context (current_user, policy_used)
      def context
        super.merge(current_person: current_user&.person)
      end

      def with_current_agent_context
        if token_actor&.active?
          token_actor.apply_to_current!
        else
          Current.person = current_user&.person
          Current.agent = Current.person
        end
        yield
      ensure
        Current.reset
      end

      def current_platform_manager?
        current_user&.permitted_to?('manage_platform', Current.platform)
      end

      def trusted_oauth_application?
        oauth2_authenticated? && doorkeeper_token&.application&.trusted?
      end

      def require_trusted_oauth_application_or_platform_manager!
        return if trusted_oauth_application? || current_platform_manager?

        render json: { error: 'forbidden' }, status: :forbidden
      end

      # Check if this is a Devise controller (auth endpoints)
      def devise_controller?
        is_a?(Devise::SessionsController) ||
          is_a?(Devise::RegistrationsController) ||
          is_a?(Devise::PasswordsController) ||
          is_a?(Devise::ConfirmationsController)
      end
    end
  end
end
