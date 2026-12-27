# frozen_string_literal: true

require 'rails_helper'

# MF-1, AL-1: enrolment works by keyboard and passes axe in every locale.
RSpec.describe 'Second factor enrolment', :accessibility, :js, :no_auth, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  def axe_clean
    be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  %w[en es fr uk].each do |locale|
    it "enrols by keyboard and passes axe in #{locale}" do
      capybara_login_as_platform_manager
      visit better_together.second_factor_path(locale:)
      expect(page).to axe_clean.within('#second-factor')

      find_by_id('second-factor-start').send_keys(:enter)
      expect(page).to have_css('#second-factor-qr svg')
      expect(page).to axe_clean.within('#second-factor-setup')

      secret = find_by_id('second-factor-secret').text.delete(' ')
      find_by_id('otp_attempt').send_keys(ROTP::TOTP.new(secret).at(Time.current), :enter)

      expect(page).to have_css('.second-factor-code', count: 10)
      expect(page).to axe_clean.within('#second-factor-backup-codes')
    end

    # MF-3, AL-1: signing in stops at the code page, which works by keyboard and passes axe.
    it "asks for a code after the password in #{locale}" do
      user = find_or_create_test_user('member@example.test', 'SecureTest123!@#', :user)
      user.start_second_factor_enrolment!
      code = user.confirm_second_factor!(ROTP::TOTP.new(user.otp_secret).at(Time.current)).first

      visit better_together.new_user_session_path(locale:)
      fill_in 'user[email]', with: user.email
      fill_in 'user[password]', with: 'SecureTest123!@#'
      find_field('user[password]').send_keys(:enter)

      expect(page).to have_css('#second-factor-challenge-form')
      expect(page).to axe_clean.within('#second-factor-challenge')

      find_by_id('otp_attempt').send_keys('000000x', :enter)
      expect(page).to have_css('#otp-attempt-error')
      expect(page).to axe_clean.within('#second-factor-challenge')

      find_by_id('otp_attempt').send_keys(code, :enter)
      expect(page).to have_no_css('#second-factor-challenge')
    end
  end
end
