# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Reverting a public profile', :no_auth do
  let(:locale) { I18n.default_locale }
  let(:user) { create(:better_together_user, :confirmed) }
  let(:person) { user.person }
  let(:path) { better_together.person_path(person, locale:) }

  before do
    configure_host_platform.update!(privacy: 'public')
    person.update_columns(privacy: 'public') # rubocop:disable Rails/SkipsModelValidations
  end

  it 'stops showing a signed-out visitor the profile on the very next request (AC-V19)' do
    get path
    shown = Nokogiri::HTML(response.body).at_css('#profile-name')&.text.to_s.strip
    cache_control = response.headers['Cache-Control']

    person.update!(privacy: 'private')
    get path

    expect(shown).to eq(person.name), "cache headers: #{cache_control}"
    expect(Nokogiri::HTML(response.body).at_css('#profile-name')).to be_nil, "status #{response.status}, #{cache_control}"
  end
end
