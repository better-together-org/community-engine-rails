# frozen_string_literal: true

module BetterTogether
  module Users
    # Asks for the second factor of a sign-in that is being held. Nobody is signed in on this page.
    class SecondFactorChallengesController < ApplicationController
      include DeviseLocales
      include ::Devise::Controllers::Rememberable

      skip_before_action :check_platform_privacy, raise: false
      before_action :never_cache
      before_action :require_pending_sign_in, except: :destroy

      # GET /users/second-factor
      def show; end

      # POST /users/second-factor
      def create
        return give_up(t('.too_many')) unless SecondFactorGate.attempt_allowed?(@pending_user)
        return refuse_code unless @pending_user.verify_second_factor!(params[:otp_attempt])

        finish_sign_in
      end

      # DELETE /users/second-factor
      def destroy
        give_up(nil)
      end

      private

      # Never the page to come back to: sign-in would redirect to it, and it would redirect to sign-in.
      def storable_location?
        false
      end

      def require_pending_sign_in
        @pending_user = SecondFactorGate.pending_user(session)
        give_up(t('better_together.users.second_factor_challenges.expired')) unless @pending_user
      end

      def finish_sign_in # rubocop:disable Metrics/AbcSize
        SecondFactorGate.clear_attempts(@pending_user)
        pending = session.delete(SecondFactorGate::PENDING)
        request.env[BetterTogether::Oidc::METHODS_ENV] = Array(pending['methods']) | %w[otp mfa]
        request.env[SecondFactorGate::ENV_PASSED] = @pending_user.id
        sign_in(:user, @pending_user, event: :authentication)
        remember_me(@pending_user) if pending['remember']
        redirect_to after_sign_in_path_for(@pending_user), status: :see_other, allow_other_host: false
      end

      def refuse_code
        @code_refused = true
        render :show, status: :unprocessable_content
      end

      def give_up(message)
        session.delete(SecondFactorGate::PENDING)
        redirect_to new_user_session_path(locale: I18n.locale), status: :see_other, alert: message
      end

      def never_cache
        response.headers['Cache-Control'] = 'no-store'
      end
    end
  end
end
