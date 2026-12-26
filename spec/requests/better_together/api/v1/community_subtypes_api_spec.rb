# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Community subtypes in the communities API', :no_auth do
  let(:user) { create(:better_together_user, :confirmed) }
  let(:headers) { api_auth_headers(user, token: api_sign_in_and_get_token(user)) }

  it 'lists a governing body as a community', :aggregate_failures do
    community = create(:better_together_community, privacy: 'public')
    body = community.becomes!(BetterTogether::GoverningBody).tap(&:save!)

    get '/api/v1/communities', headers: headers

    expect(response).to have_http_status(:ok)
    record = JSON.parse(response.body)['data'].find { |entry| entry['id'] == body.id }
    expect(record&.fetch('type')).to eq('communities')
  end
end
