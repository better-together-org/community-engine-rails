# frozen_string_literal: true

require 'rails_helper'

# MF-1, MF-2, AP-4: a person sets up, renews and removes their own second factor.
RSpec.describe 'Setting up a second factor', :no_auth do
  let(:locale) { I18n.default_locale }
  let(:password) { 'SecureTest123!@#' }
  let!(:user) { find_or_create_test_user('member@example.test', password, :user) }
  let(:show_path) { better_together.second_factor_path(locale:) }

  before { login(user.email, password) }

  def code_now
    ROTP::TOTP.new(user.reload.otp_secret).at(Time.current)
  end

  def enrol
    post better_together.setup_second_factor_path(locale:)
    post better_together.second_factor_path(locale:), params: { otp_attempt: code_now }
    travel 1.minute
  end

  it 'turns on only after a code from the app, and shows the backup codes once', :aggregate_failures do
    post better_together.setup_second_factor_path(locale:)
    post better_together.second_factor_path(locale:), params: { otp_attempt: 'wrong' }
    expect(response).to have_http_status(:unprocessable_content)
    expect(user.reload.second_factor?).to be(false)

    post better_together.second_factor_path(locale:), params: { otp_attempt: code_now }

    expect(parsed_response.css('.second-factor-code').size).to eq(10)
    expect(response.headers['Cache-Control']).to eq('no-store')
    expect(user.reload.second_factor?).to be(true)
  end

  it 'never shows the key again once on' do
    enrol
    get better_together.setup_second_factor_path(locale:)

    expect(response).to redirect_to(show_path)
  end

  it 'does not let an abandoned setup be finished later without the password', :aggregate_failures do
    post better_together.setup_second_factor_path(locale:)
    travel 1.hour

    get better_together.setup_second_factor_path(locale:)
    expect(response).to redirect_to(show_path)

    post better_together.second_factor_path(locale:), params: { otp_attempt: code_now }
    expect(user.reload.second_factor?).to be(false)
  end

  it 'lets a password given at the start cover the rest of the setup' do
    travel 1.hour
    post better_together.setup_second_factor_path(locale:), params: { current_password: password }
    post better_together.second_factor_path(locale:), params: { otp_attempt: code_now }

    expect(user.reload.second_factor?).to be(true)
  end

  it 'sends a second press of Turn on to the settings, not back to the key' do
    enrol
    post better_together.second_factor_path(locale:), params: { otp_attempt: 'again' }

    expect(response).to redirect_to(show_path)
  end

  context 'when the sign-in is no longer recent' do
    before do
      enrol
      travel 1.hour
    end

    it 'keeps the factor without the password', :aggregate_failures do
      delete better_together.second_factor_path(locale:), params: { current_password: 'wrong' }

      expect(response).to redirect_to(show_path)
      expect(user.reload.second_factor?).to be(true)
    end

    it 'removes it with the password' do
      delete better_together.second_factor_path(locale:), params: { current_password: password }

      expect(user.reload.second_factor?).to be(false)
    end

    it 'makes new backup codes only with the password', :aggregate_failures do
      before = user.reload.otp_backup_codes
      post better_together.backup_codes_second_factor_path(locale:)
      expect(user.reload.otp_backup_codes).to eq(before)

      post better_together.backup_codes_second_factor_path(locale:), params: { current_password: password }
      expect(user.reload.otp_backup_codes).not_to eq(before)
    end
  end

  it 'is unavailable without encryption keys', :aggregate_failures do
    allow(BetterTogether::SecondFactorAccount).to receive(:available?).and_return(false)
    post better_together.setup_second_factor_path(locale:)

    expect(user.reload.otp_secret).to be_nil
    get show_path
    expect(parsed_response.at_css('#second-factor-unavailable')).to be_present
  end
end
