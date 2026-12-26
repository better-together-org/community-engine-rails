# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the screen that asks a person to let another app use their account.
RSpec.describe 'Sign-in consent DOM contract', :as_user, type: :request do # rubocop:disable RSpec/DescribeClass
  it 'names the app and offers to allow or deny, carrying the nonce both ways' do
    get oidc_consent_path(locale: I18n.default_locale)
    doc = parsed_response

    expect(doc.at_css('#oidc-consent #oidc-consent-prompt').text).to include('Partner app')
    expect(doc.at_css('#oidc-consent #oauth-permissions li')).to be_present
    expect(doc.at_css('#oidc-consent-allow')).to be_present
    expect(doc.at_css('#oidc-consent-deny')).to be_present
    expect(doc.css('#oidc-consent input[name=nonce][value=n-1]').size).to eq(2)
  end
end
