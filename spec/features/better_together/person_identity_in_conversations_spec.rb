# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Profile visibility in conversations', :accessibility, :js, :no_auth do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let!(:viewer) do
    configure_host_platform
    find_or_create_test_user('identity-viewer@example.test', 'SecureTest123!@#', :user)
  end
  let!(:partner) { create(:better_together_person, name: 'Quiet Partner', privacy: 'private') }
  let!(:conversation) do
    create(:better_together_conversation, creator: partner, participants: [partner, viewer.person])
  end

  before { capybara_sign_in_user('identity-viewer@example.test', 'SecureTest123!@#') }

  it 'names a private conversation partner without linking or opening their profile (AC-V10)' do
    visit better_together.conversation_path(conversation, locale:)

    expect(page).to have_css('.conversation-participants', text: 'Quiet Partner', wait: 15)
    expect(page).to have_no_link('Quiet Partner')

    visit better_together.person_path(partner, locale:)
    expect(page).to have_text('Page Not Found')
    expect(page).to have_no_text('Quiet Partner')
  end

  it 'keeps a private conversation partner reportable' do
    visit better_together.conversation_path(conversation, locale:)
    find('.conversation-details [data-bs-toggle="dropdown"]').click
    expect(page).to be_axe_clean
      .within('.conversation-details .dropdown-menu')
      .according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
    click_link 'Report Quiet Partner'

    expect(page).to have_current_path(/reports/, wait: 15)
    expect(page).to have_css('form', text: /\S/)
    expect(page).to have_no_text('Page Not Found')
  end

  it 'offers no visibility control on the profile form (AC-V8)' do
    visit better_together.edit_person_path(viewer.person, locale:)

    expect(page).to have_no_field('person[privacy]', visible: :all)
  end
end
