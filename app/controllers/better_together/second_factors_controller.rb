# frozen_string_literal: true

module BetterTogether
  # A person sets up, renews and removes their own second factor. Acts only on the signed-in account.
  class SecondFactorsController < ApplicationController
    # How long after signing in a change needs no password.
    RECENT_SIGN_IN = 10.minutes
    PROVED_AT = 'better_together_second_factor_proved_at'

    skip_before_action :require_second_factor_enrolment # this is where it is set up
    before_action :authenticate_user!
    before_action :authorize_own_factor
    before_action :require_encryption, except: :show
    before_action :require_recent_proof, only: %i[start setup create backup_codes destroy]
    before_action :never_cache
    after_action :verify_authorized
    helper_method :recently_signed_in?
    # A held session must not be a way to guess the account password.
    rate_limit to: 10, within: 10.minutes, by: -> { current_user&.id }, only: %i[start create backup_codes destroy],
               with: -> { head :too_many_requests }

    # GET /settings/second-factor
    def show; end

    # POST /settings/second-factor/setup
    def start
      current_user.start_second_factor_enrolment!
      redirect_to setup_second_factor_path(locale: I18n.locale), status: :see_other
    end

    # GET /settings/second-factor/setup
    def setup
      return redirect_to second_factor_path(locale: I18n.locale) unless enrolling?

      load_enrolment
    end

    # POST /settings/second-factor
    def create
      return redirect_to second_factor_path(locale: I18n.locale), status: :see_other unless enrolling?

      @codes = current_user.confirm_second_factor!(params[:otp_attempt].to_s.delete(' '))
      return refuse_code unless @codes

      # This session has just shown a code, so it is not asked again.
      session[SecondFactorGate::PASSED] = SecondFactorGate.stamp(current_user)
      render :backup_codes
    end

    # POST /settings/second-factor/backup-codes
    def backup_codes
      @codes = current_user.replace_backup_codes!
      return redirect_to second_factor_path(locale: I18n.locale), status: :see_other unless @codes

      render :backup_codes
    end

    # DELETE /settings/second-factor
    def destroy
      current_user.remove_second_factor!
      forget_code_sign_in
      redirect_to second_factor_path(locale: I18n.locale), status: :see_other, notice: t('.removed')
    end

    private

    def authorize_own_factor
      authorize current_user, :manage?, policy_class: SecondFactorPolicy
    end

    def require_encryption
      return if SecondFactorAccount.available?

      redirect_to second_factor_path(locale: I18n.locale), status: :see_other
    end

    # A session left open, or restored by "remember me", must not be enough to change the factor.
    def require_recent_proof
      return if recently_signed_in? || proved_lately?

      return session[PROVED_AT] = Time.current.to_i if current_user.valid_password?(params[:current_password].to_s)

      redirect_to second_factor_path(locale: I18n.locale), status: :see_other, alert: t('better_together.second_factors.confirm_it_is_you')
    end

    def recently_signed_in?
      recent?(session[BetterTogether::Oidc::SIGNED_IN_AT])
    end

    # A password given a moment ago covers the rest of the same task.
    def proved_lately?
      recent?(session[PROVED_AT])
    end

    def recent?(time)
      time.present? && Time.at(time.to_i) > RECENT_SIGN_IN.ago
    end

    # The session no longer counts as having passed a second step with the factor just removed.
    def forget_code_sign_in
      session.delete(SecondFactorGate::PASSED)
      methods = Array(session[BetterTogether::Oidc::METHODS])
      session[BetterTogether::Oidc::METHODS] = methods - %w[otp mfa] if methods.include?('otp')
    end

    def enrolling?
      current_user.otp_secret.present? && !current_user.second_factor?
    end

    def refuse_code
      # A second press of the button arrives after the first has already turned it on.
      return redirect_to second_factor_path(locale: I18n.locale), status: :see_other if current_user.second_factor?

      load_enrolment
      @code_refused = true
      render :setup, status: :unprocessable_content
    end

    def load_enrolment
      @secret = current_user.otp_secret
      @uri = current_user.otp_provisioning_uri(current_user.email, issuer: helpers.host_platform&.name.to_s)
    end

    def never_cache
      response.headers['Cache-Control'] = 'no-store'
    end
  end
end
