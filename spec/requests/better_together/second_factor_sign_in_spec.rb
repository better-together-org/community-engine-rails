# frozen_string_literal: true

require 'rails_helper'

# MF-2, MF-3, AP-1, AP-4: no way of signing in skips a second factor.
RSpec.describe 'Signing in with a second factor', :no_auth do
  let(:locale) { I18n.default_locale }
  let(:password) { 'SecureTest123!@#' }
  let!(:user) { find_or_create_test_user('member@example.test', password, :user) }
  let(:challenge_path) { better_together.second_factor_challenge_path(locale:) }
  let(:settings_path) { better_together.second_factor_path(locale:) }

  let(:backup_codes) { [] }

  before { allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new) }

  def enrol
    user.start_second_factor_enrolment!
    backup_codes.concat(user.confirm_second_factor!(code_now))
    travel 1.minute
  end

  def code_now
    ROTP::TOTP.new(user.reload.otp_secret).at(Time.current)
  end

  def sign_in_with_password(extra = {})
    post better_together.user_session_path(locale:), params: { user: { email: user.email, password: }.merge(extra) }
  end

  def give(code)
    post challenge_path, params: { otp_attempt: code }
  end

  def api_sign_in(extra = {})
    post '/api/auth/sign-in', params: { user: { email: user.email, password: }.merge(extra) }, as: :json
  end

  def signed_in?
    get settings_path
    response.successful?
  end

  context 'without one' do
    it 'signs in as before', :aggregate_failures do
      sign_in_with_password

      expect(response).not_to redirect_to(challenge_path)
      expect(signed_in?).to be(true)
    end
  end

  context 'with one' do
    before { enrol }

    it 'holds the password sign-in until a code is given', :aggregate_failures do
      sign_in_with_password
      expect(response).to redirect_to(challenge_path)
      expect(signed_in?).to be(false)

      get challenge_path
      expect(response.body).to include('second-factor-challenge-form')

      give(code_now)
      expect(signed_in?).to be(true)
    end

    it 'accepts a backup code once', :aggregate_failures do
      sign_in_with_password
      give(backup_codes.first)
      expect(signed_in?).to be(true)

      delete better_together.destroy_user_session_path(locale:)
      sign_in_with_password
      give(backup_codes.first)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'refuses a wrong code, and a right one after too many', :aggregate_failures do
      sign_in_with_password
      BetterTogether::SecondFactorGate::ATTEMPTS.times { give('000000x') }
      expect(response).to have_http_status(:unprocessable_content)

      give(code_now)
      expect(response).to redirect_to(better_together.new_user_session_path(locale:))
      expect(signed_in?).to be(false)
    end

    it 'gives a held sign-in only a few minutes', :aggregate_failures do
      sign_in_with_password
      travel BetterTogether::SecondFactorGate::PENDING_FOR + 1.second

      give(code_now)
      expect(response).to redirect_to(better_together.new_user_session_path(locale:))
      expect(signed_in?).to be(false)
    end

    it 'asks nothing of a visitor with no held sign-in' do
      give(code_now)

      expect(response).to redirect_to(better_together.new_user_session_path(locale:))
    end

    it 'remembers the browser only after the code', :aggregate_failures do
      travel_back # a frozen clock makes the cookie look as old as the account's remember mark
      sign_in_with_password(remember_me: '1')
      expect(cookies['remember_user_token']).to be_blank

      give(backup_codes.first)
      expect(cookies['remember_user_token']).to be_present

      cookies.delete(Rails.application.config.session_options[:key])
      expect(signed_in?).to be(true)
    end

    it 'does not sign in after a password reset without a code', :aggregate_failures do
      token = user.send_reset_password_instructions
      put better_together.user_password_path(locale:),
          params: { user: { reset_password_token: token, password: 'Another123!@#pass',
                            password_confirmation: 'Another123!@#pass' } }

      expect(signed_in?).to be(false)
    end

    it 'keeps a proven session through a password change', :aggregate_failures do
      sign_in_with_password
      give(code_now)

      put better_together.user_registration_path(locale:),
          params: { user: { current_password: password, password: 'Another123!@#pass',
                            password_confirmation: 'Another123!@#pass' } }

      expect(signed_in?).to be(true)
    end

    it 'records how the session signed in', :aggregate_failures do
      sign_in_with_password
      give(code_now)

      expect(session[BetterTogether::Oidc::METHODS]).to eq(%w[pwd otp mfa])
    end

    describe 'by the API' do
      it 'gives no token for the password alone', :aggregate_failures do
        api_sign_in

        expect(response).to have_http_status(:unauthorized)
        expect(response.parsed_body['code']).to eq('second_factor_required')
        expect(response.headers['Authorization']).to be_blank
      end

      it 'gives a token with a good code, and the token works', :aggregate_failures do
        api_sign_in(otp_attempt: code_now)
        token = response.headers['Authorization']
        expect(token).to be_present

        get '/api/v1/quotas', headers: { 'Authorization' => token, 'Accept' => 'application/vnd.api+json' }
        expect(response).to have_http_status(:ok)
      end
    end
  end

  it 'forgets remembered browsers when the factor is turned on' do
    sign_in_with_password(remember_me: '1')
    enrol
    cookies.delete(Rails.application.config.session_options[:key])

    expect(signed_in?).to be(false)
  end
end
