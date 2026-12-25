# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Choosing profile visibility', :accessibility, :js, :no_auth do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let!(:platform) do
    configure_host_platform.tap { |host| host.update!(feature_gate_rollouts: { 'profile_visibility' => 'stable' }) }
  end
  let!(:user) { find_or_create_test_user('visibility-chooser@example.test', 'SecureTest123!@#', :user) }
  let(:wcag) { %i[wcag2a wcag2aa wcag21a wcag21aa] }

  before do
    user.person.update_columns(privacy: 'private') # rubocop:disable Rails/SkipsModelValidations
    capybara_sign_in_user('visibility-chooser@example.test', 'SecureTest123!@#')
  end

  def open_privacy_settings(in_locale = locale)
    visit "#{better_together.settings_path(locale: in_locale)}#privacy"
    expect(page).to have_css('#privacy.show.active #profile-visibility-form', wait: 15)
  end

  it 'opens a profile after agreement and closes it in one click (AC-V1, V2, V3, V4, V5)' do
    open_privacy_settings
    expect(page).to have_css('#profile-visibility-preview')
    expect(page).to have_checked_field('profile-visibility-choice-private')

    choose 'profile-visibility-choice-community'
    click_button 'profile-visibility-save'
    expect(page).to have_css('#profile-visibility-error', wait: 15)
    expect(page).to have_checked_field('profile-visibility-choice-community')

    check 'accept_agreement'
    click_button 'profile-visibility-save'
    expect(page).to have_css('#profile-visibility-current[data-visibility="community"]', wait: 15)

    click_button 'profile-visibility-make-private'
    expect(page).to have_css('#profile-visibility-current[data-visibility="private"]', wait: 15)
  end

  it 'shows the current level on the profile form and links to the settings (AC-V1)' do
    visit better_together.edit_person_path(user.person, locale:)
    within('#profile-form-visibility', wait: 15) do
      expect(page).to have_css('li', count: 2)
      find('a[href$="#privacy"]').click
    end

    expect(page).to have_css('#privacy.show.active', wait: 15)
  end

  %i[en es fr uk].each do |each_locale|
    { 'desktop' => [1440, 900], 'mobile' => [390, 844] }.each do |device, size|
      it "passes accessibility checks in #{each_locale} on #{device} (AC-V12)" do
        page.current_window.resize_to(*size)
        open_privacy_settings(each_locale)

        expect(page).to be_axe_clean.within('#profile-visibility-settings').according_to(*wcag)
        visit better_together.edit_person_path(user.person, locale: each_locale)
        expect(page).to have_css('#profile-form-visibility', wait: 15)
        expect(page).to be_axe_clean.within('#profile-form-visibility').according_to(*wcag)
      end
    end
  end
end
