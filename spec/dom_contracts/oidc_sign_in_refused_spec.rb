# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the page that explains why another app could not sign someone in.
RSpec.describe 'Sign-in refused DOM contract', :as_user, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }

  it 'names the reason in an alert and offers a way home' do
    get better_together.oidc_refusal_path(locale:, reason: 'not_a_member')
    doc = parsed_response

    expect(response).to have_http_status(:forbidden)
    expect(doc.at_css('#oidc-sign-in-refused .oidc-refusal-reason[role=alert]')).to be_present
    expect(doc.at_css('#oidc-refusal-home-link')).to be_present
  end

  it 'never echoes an unknown reason' do
    get better_together.oidc_refusal_path(locale:, reason: 'made_up_reason')

    expect(response.body).not_to include('made_up_reason</div>')
    expect(parsed_response.at_css('.oidc-refusal-reason').text).not_to include('translation missing')
  end
end
