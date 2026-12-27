# frozen_string_literal: true

module BetterTogether
  module Users
    # Stops a reset from the link in the email. Someone locked out cannot sign in, so the signed link is the proof.
    class SecondFactorResetCancellationsController < ApplicationController
      include DeviseLocales

      skip_before_action :check_platform_privacy, raise: false
      skip_before_action :require_second_factor_enrolment, raise: false
      before_action :never_cache
      before_action :set_reset

      # GET /users/second-factor-reset?token=
      def show; end

      # POST /users/second-factor-reset
      def create
        @reset.cancel!(by: @reset.subject)
        redirect_to new_user_session_path(locale: I18n.locale), status: :see_other, notice: t('.cancelled')
      end

      private

      # Fetching the link changes nothing, so a mail scanner that follows it does no harm.
      def set_reset
        @reset = BetterTogether::MfaResetRequest.find_by_cancel_token(params[:token])
        return if @reset&.pending?

        expired = t('better_together.users.second_factor_reset_cancellations.expired')
        redirect_to new_user_session_path(locale: I18n.locale), status: :see_other, alert: expired
      end

      def never_cache
        response.headers['Cache-Control'] = 'no-store'
        response.headers['Referrer-Policy'] = 'no-referrer'
      end
    end
  end
end
