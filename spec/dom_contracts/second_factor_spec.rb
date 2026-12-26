# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the second factor screens.
RSpec.describe 'Second factor DOM contract', :as_user, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }

  it 'offers setup, then shows the picture, the key and a labelled code field', :aggregate_failures do
    get better_together.second_factor_path(locale:)
    expect(parsed_response.at_css('#second-factor #second-factor-start-form #second-factor-start')).to be_present

    post better_together.setup_second_factor_path(locale:)
    follow_redirect!
    doc = Nokogiri::HTML(response.body)

    expect(doc.at_css('#second-factor-qr[role="img"][aria-label] svg')).to be_present
    expect(doc.at_css('#second-factor-secret')).to be_present
    expect(doc.at_css('label[for="otp_attempt"]')).to be_present
    expect(doc.at_css('#otp_attempt[autocomplete="one-time-code"]')).to be_present
  end

  it 'is linked from the account settings' do
    get better_together.settings_path(locale:)

    expect(parsed_response.at_css('#settings-second-factor-link')).to be_present
  end
end
