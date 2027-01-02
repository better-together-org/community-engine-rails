# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Profile visibility card in dark mode and its byline wording', :accessibility, :js, :no_auth do
  include BetterTogether::CapybaraFeatureHelpers

  let!(:platform) do
    configure_host_platform.tap do |host|
      host.update!(privacy: 'public',
                   feature_gate_rollouts: { 'profile_visibility' => 'stable', 'public_profiles' => 'stable' })
    end
  end
  let!(:user) { find_or_create_test_user('wording-chooser@example.test', 'SecureTest123!@#', :user) }

  after { platform.reload.update!(privacy: 'public', feature_gate_rollouts: {}) }

  before { user.person.update_columns(privacy: 'community') } # rubocop:disable Rails/SkipsModelValidations

  def open_privacy_settings(locale)
    capybara_sign_in_user('wording-chooser@example.test', 'SecureTest123!@#')
    visit "#{better_together.settings_path(locale:)}#privacy"
    expect(page).to have_css('#privacy.show.active #profile-visibility-make-private', wait: 15)
  end

  %i[en es fr uk].each do |locale|
    it "says bylines show the name and keeps dark mode contrast in #{locale}" do
      open_privacy_settings(locale)
      page.execute_script("document.documentElement.setAttribute('data-bs-theme', 'dark')")

      expect(page).to have_css('#profile-visibility-credits-note',
                               text: I18n.t('better_together.settings.profile_visibility.credits_note', locale:))
      expect(page).to have_css('#profile-identity-help-anonymous',
                               text: I18n.t('better_together.settings.profile_identity.choices.anonymous.description',
                                            locale:))
      expect(page).to be_axe_clean.within('#profile-visibility-make-private').checking_only('color-contrast')
    end
  end
end
