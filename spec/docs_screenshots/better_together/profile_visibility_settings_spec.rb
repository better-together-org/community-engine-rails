# frozen_string_literal: true

require 'rails_helper'

# Capture: RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec spec/docs_screenshots/better_together/profile_visibility_settings_spec.rb
RSpec.describe 'Documentation screenshots for profile visibility settings', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let(:host_platform) do
    configure_host_platform.tap do |platform|
      platform.update!(privacy: 'public', feature_gate_rollouts: { 'profile_visibility' => 'stable' })
    end
  end
  let!(:member) do
    host_platform
    find_or_create_test_user('visibility-member@example.test', 'SecureTest123!@#', :user)
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after do
    host_platform.reload.update!(privacy: 'public', feature_gate_rollouts: {})
    Current.platform = nil
  end

  # Both devices run in one example, so each starts from a private profile with no agreement on record.
  def start_private
    member.person.reload.update_columns(privacy: 'private') # rubocop:disable Rails/SkipsModelValidations
    BetterTogether::AgreementParticipant.where(participant: member.person,
                                               agreement: BetterTogether::ProfileVisibility.agreement).delete_all
  end

  def open_privacy_tab
    visit "#{better_together.settings_path(locale:)}#privacy"
    expect(page).to have_css('#privacy.show.active #profile-visibility-form', wait: 15)
    sleep 1 # let the tab's fade finish before the capture
  end

  def save_community(accept:)
    open_privacy_tab
    choose 'profile-visibility-choice-community'
    check 'accept_agreement' if accept
    click_button 'profile-visibility-save'
  end

  def scroll_to_target(selector)
    execute_script("document.querySelector('#{selector}').scrollIntoView({block: 'center', behavior: 'instant'})")
    sleep 1
  end

  def capture(name, annotated, callout)
    BetterTogether::CapybaraScreenshotEngine.capture(
      "profile_visibility_#{name}_#{annotated ? 'annotated' : 'plain'}",
      device: :both, callouts: annotated ? [callout] : [],
      metadata: { locale:, role: 'user', feature_set: 'profile_visibility', flow: 'profile_visibility',
                  source_spec: self.class.metadata[:file_path] }
    ) do
      start_private
      capybara_sign_in_user('visibility-member@example.test', 'SecureTest123!@#')
      yield
    end
  end

  [true, false].each do |annotated|
    it "captures the privacy settings, #{annotated ? 'annotated' : 'plain'}" do # rubocop:disable RSpec/NoExpectationExample
      callout = { id: 'choices', selector: '#profile-visibility-form', title: 'Who can see your profile',
                  bullets: ['Each choice says what it means; opening up asks for your agreement.'] }
      capture('settings', annotated, callout) do
        open_privacy_tab
      end
    end

    it "captures the missing agreement error, #{annotated ? 'annotated' : 'plain'}" do
      callout = { id: 'agreement', selector: '#profile-visibility-agreement', title: 'Agreement needed',
                  bullets: ['Saving without agreeing keeps your choice on screen and changes nothing.'] }
      capture('agreement_error', annotated, callout) do
        save_community(accept: false)
        expect(page).to have_css('#profile-visibility-error', wait: 15)
        scroll_to_target('#profile-visibility-agreement')
      end
    end

    it "captures a saved community profile, #{annotated ? 'annotated' : 'plain'}" do
      callout = { id: 'private', selector: '#profile-visibility-make-private', title: 'Back to private',
                  bullets: ['One click closes the profile again, with no agreement step.'] }
      capture('saved', annotated, callout) do
        save_community(accept: true)
        expect(page).to have_css('#profile-visibility-current[data-visibility="community"]', wait: 15)
        sleep 1 # tab fade
        scroll_to_target('#profile-visibility-make-private')
      end
    end

    it "captures the profile form entry, #{annotated ? 'annotated' : 'plain'}" do
      callout = { id: 'entry', selector: '#profile-form-visibility', title: 'Current visibility',
                  bullets: ['The profile form shows your current level and links to the settings.'] }
      capture('profile_form', annotated, callout) do
        visit better_together.edit_person_path(member.person, locale:)
        expect(page).to have_css('#profile-form-visibility', wait: 15)
      end
    end
  end
end
