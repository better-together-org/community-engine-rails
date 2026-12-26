# frozen_string_literal: true

require 'rails_helper'

# Capture: RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec spec/docs_screenshots/better_together/profile_visibility_public_spec.rb
RSpec.describe 'Documentation screenshots for public profiles', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let(:host_platform) do
    configure_host_platform.tap do |platform|
      platform.update!(privacy: 'public',
                       feature_gate_rollouts: { 'profile_visibility' => 'stable', 'public_profiles' => 'stable' })
    end
  end
  let!(:member) do
    host_platform
    find_or_create_test_user('public-member@example.test', 'SecureTest123!@#', :user)
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after do
    host_platform.reload.update!(privacy: 'public', feature_gate_rollouts: {})
    Current.platform = nil
  end

  def capture(name, annotated, callout, &)
    BetterTogether::CapybaraScreenshotEngine.capture(
      "profile_visibility_#{name}_#{annotated ? 'annotated' : 'plain'}",
      device: :both, callouts: annotated ? [callout] : [],
      metadata: { locale:, role: 'user', feature_set: 'profile_visibility', flow: 'profile_visibility',
                  source_spec: self.class.metadata[:file_path] }, &
    )
  end

  def open_privacy_tab(selector)
    capybara_sign_in_user('public-member@example.test', 'SecureTest123!@#')
    visit "#{better_together.settings_path(locale:)}#privacy"
    expect(page).to have_css('#privacy.show.active #profile-visibility-form', wait: 15)
    sleep 1 # let the tab's fade finish before the capture
    execute_script("document.querySelector('#{selector}').scrollIntoView({block: 'center', behavior: 'instant'})")
    sleep 1
  end

  [true, false].each do |annotated|
    variant = annotated ? 'annotated' : 'plain'

    it "captures the public choice, #{variant}" do
      callout = { id: 'public', selector: '#profile-visibility-choice-public', title: 'Public',
                  bullets: ['Offered only when the platform turns public profiles on.'] }
      capture('public_choice', annotated, callout) do
        open_privacy_tab('#profile-visibility-choice-public')
        expect(page).to have_css('#profile-visibility-choice-public')
      end
    end

    it "captures the platform ceiling warning, #{variant}" do # rubocop:disable RSpec/NoExpectationExample
      host_platform.update!(privacy: 'private')
      callout = { id: 'ceiling', selector: '#profile-visibility-ceiling',
                  title: 'Platform limit', bullets: ['Says when the platform would hide a public profile.'] }
      capture('public_ceiling', annotated, callout) do
        open_privacy_tab('#profile-visibility-ceiling')
      end
    end

    it "captures the profile form with public offered, #{variant}" do # rubocop:disable RSpec/NoExpectationExample
      callout = { id: 'entry', selector: '#profile-form-visibility', title: 'Current visibility',
                  bullets: ['The profile form lists Public too when the platform offers it.'] }
      capture('public_profile_form', annotated, callout) do
        capybara_sign_in_user('public-member@example.test', 'SecureTest123!@#')
        visit better_together.edit_person_path(member.person, locale:)
        expect(page).to have_css('#profile-form-visibility', wait: 15)
      end
    end

    it "captures a public profile as a signed-out visitor, #{variant}" do
      member.person.update_columns(privacy: 'public') # rubocop:disable Rails/SkipsModelValidations
      callout = { id: 'name', selector: '#profile-name', title: 'Public profile',
                  bullets: ['What anyone on the web sees once a member chooses Public.'] }
      capture('public_visitor', annotated, callout) do
        visit better_together.new_user_session_path(locale:)
        expect(page).to have_field('user[email]', wait: 15)
        visit better_together.person_path(member.person, locale:)
        expect(page).to have_css('#profile-name', wait: 15)
      end
    end
  end
end
