# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Profile visibility in conversations', :accessibility, :js do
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

    expect(page).to have_css('.conversation-participants', text: 'Quiet Partner')
    expect(page).to have_no_link('Quiet Partner')

    visit better_together.person_path(partner, locale:)
    expect(page).to have_text('Page Not Found')
    expect(page).to have_no_text('Quiet Partner')
  end

  it 'offers no visibility control on the profile form (AC-V8)' do
    visit better_together.edit_person_path(viewer.person, locale:)

    expect(page).to have_no_field('person[privacy]', visible: :all)
  end
end
