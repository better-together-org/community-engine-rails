# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Notice switches in the people API', :no_auth, :notices do
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:user) { notice_member(platform) }
  let(:other) { notice_member(platform) }

  let(:public_person) { user.person.tap { |p| p.update!(privacy: 'public') } }

  def attributes_seen_by(viewer)
    token = api_sign_in_and_get_token(viewer)
    get "/api/v1/people/#{public_person.id}", headers: api_auth_headers(viewer, token:)
    expect(response).to have_http_status(:ok)
    JSON.parse(response.body).dig('data', 'attributes')
  end

  it 'shows the switches to their owner only', :aggregate_failures do
    keys = BetterTogether::NoticePreferences::ATTRIBUTES.map { |a| a.to_s.dasherize }
    underscored = BetterTogether::NoticePreferences::ATTRIBUTES.map(&:to_s)

    expect(attributes_seen_by(user).keys & (keys + underscored)).not_to be_empty
    expect(attributes_seen_by(other).keys & (keys + underscored)).to be_empty
  end
end
