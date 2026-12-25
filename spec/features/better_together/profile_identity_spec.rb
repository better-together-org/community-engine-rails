# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Choosing how your name appears', :accessibility, :js, :no_auth do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let!(:platform) do
    configure_host_platform.tap do |host|
      host.update!(privacy: 'public',
                   feature_gate_rollouts: { 'profile_visibility' => 'stable', 'public_profiles' => 'stable' })
    end
  end
  let!(:user) { find_or_create_test_user('identity-chooser@example.test', 'SecureTest123!@#', :user) }
  let(:author) { user.person }
  let(:post_record) { create(:better_together_post, privacy: 'public', published_at: 1.day.ago, creator: author) }
  let(:wcag) { %i[wcag2a wcag2aa wcag21a wcag21aa] }

  # Platforms outlive browser examples, so the gates and privacy set above must not carry over.
  after { platform.reload.update!(privacy: 'public', feature_gate_rollouts: {}) }

  before do
    author.update!(name: 'Robin Example')
    author.update_columns(privacy: 'private') # rubocop:disable Rails/SkipsModelValidations
    create(:comment, commentable: post_record, creator: author, content: 'A public remark')
  end

  # Proves the session really is signed out before anything is read from the page.
  def visit_post_signed_out
    Capybara.reset_sessions!
    visit better_together.new_user_session_path(locale:)
    expect(page).to have_field('user[email]', wait: 15)
    visit better_together.post_path(post_record, locale:)
  end

  def open_identity_settings(in_locale = locale)
    capybara_sign_in_user('identity-chooser@example.test', 'SecureTest123!@#')
    visit "#{better_together.settings_path(locale: in_locale)}#privacy"
    expect(page).to have_css('#privacy.show.active #profile-identity-form', wait: 15)
  end

  it 'shows a pseudonym until the person chooses to be named (AC-V14, V15, V17)' do
    visit_post_signed_out
    within('.comment', wait: 15) do
      expect(page).to have_no_text('Robin Example')
      expect(page).to have_css('img[src^="data:image/svg+xml"]')
    end

    open_identity_settings
    choose 'profile-identity-choice-named'
    check 'profile-identity-accept'
    click_button 'profile-identity-save'
    expect(page).to have_checked_field('profile-identity-choice-named', wait: 15)

    visit_post_signed_out
    within('.comment', wait: 15) { expect(page).to have_text('Robin Example') }
  end

  %i[en es fr uk].each do |tested|
    it "passes accessibility checks in #{tested} (AC-V12)" do
      open_identity_settings(tested)

      expect(page).to be_axe_clean.within('#profile-identity-settings').according_to(*wcag)
    end
  end
end
