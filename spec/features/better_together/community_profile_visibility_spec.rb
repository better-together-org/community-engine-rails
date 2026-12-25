# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Community profile visibility', :accessibility, :js, :no_auth do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let!(:viewer) do
    configure_host_platform
    find_or_create_test_user('community-viewer@example.test', 'SecureTest123!@#', :user)
  end
  let!(:person) { create(:better_together_person, name: 'Neighbourly Member', privacy: 'community') }

  before do
    host = BetterTogether::Platform.find_by(host: true)
    [viewer.person, person].each do |member|
      BetterTogether::BaselinePlatformMembership.call(person: member, platform: host)
    end
  end

  it 'opens a community profile to a platform member, not to a signed-out visitor (AC-V9)' do
    visit better_together.person_path(person, locale:)
    expect(page).to have_no_text('Neighbourly Member')

    capybara_sign_in_user('community-viewer@example.test', 'SecureTest123!@#')
    visit better_together.person_path(person, locale:)
    expect(page).to have_css('h1', text: 'Neighbourly Member', wait: 15)
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end
end
