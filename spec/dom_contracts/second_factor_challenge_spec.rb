# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the sign-in code page.
RSpec.describe 'Second factor sign-in DOM contract', :no_auth, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }
  let(:user) { find_or_create_test_user('member@example.test', 'SecureTest123!@#', :user) }

  before do
    user.start_second_factor_enrolment!
    user.confirm_second_factor!(ROTP::TOTP.new(user.otp_secret).at(Time.current))
    post better_together.user_session_path(locale:), params: { user: { email: user.email, password: 'SecureTest123!@#' } }
  end

  it 'shows a labelled code field, a submit button and a way out', :aggregate_failures do
    get better_together.second_factor_challenge_path(locale:)
    doc = Nokogiri::HTML(response.body)

    expect(doc.at_css('#second-factor-challenge #second-factor-challenge-form #second-factor-challenge-submit')).to be_present
    expect(doc.at_css('label[for="otp_attempt"]')).to be_present
    expect(doc.at_css('#otp_attempt[autocomplete="one-time-code"][aria-describedby]')).to be_present
    expect(doc.at_css('#second-factor-challenge-cancel [type="submit"]')).to be_present
  end
end
