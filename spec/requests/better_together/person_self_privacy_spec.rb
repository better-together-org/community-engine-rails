# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'People changing their own visibility', :no_auth do
  let(:user) { create(:better_together_user, :confirmed, password: 'SecureTest123!@#') }
  let(:person) { user.person }
  let(:locale) { I18n.default_locale }

  before do
    configure_host_platform
    person.update_column(:privacy, 'private') # rubocop:disable Rails/SkipsModelValidations
    sign_in user
  end

  it 'ignores a crafted privacy value on the profile form and saves the rest (AC-V7, AC-V8)' do
    patch better_together.person_path(person, locale:), params: { person: { privacy: 'public', name: 'Renamed' } }

    expect([person.reload.privacy, person.name]).to eq(%w[private Renamed])
  end

  it 'refuses a privacy change through the API (AC-V7)' do
    headers = api_auth_headers(user)
    body = { data: { type: 'people', id: person.id, attributes: { privacy: 'public' } } }

    patch "/api/v1/people/#{person.id}", params: body.to_json, headers: headers

    expect([response.status, person.reload.privacy]).to eq([400, 'private'])
  end

  it 'keeps a private conversation partner blockable (AC-V10)' do
    partner = create(:better_together_person, name: 'Quiet Partner', privacy: 'private')
    create(:better_together_conversation, creator: partner, participants: [partner, person])

    get better_together.search_person_blocks_path(locale:, q: 'Quiet'), headers: { 'Accept' => 'application/json' }

    expect(response.parsed_body.pluck('value')).to include(partner.id)
  end
end
