# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'What a profile choice does and does not change', :js, :no_auth do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let!(:platform) do
    configure_host_platform.tap do |host|
      host.update!(privacy: 'public', feature_gate_rollouts: {})
    end
  end
  let!(:user) { find_or_create_test_user('choice-limits@example.test', 'SecureTest123!@#', :user) }
  let(:author) { user.person }
  let(:post_record) { create(:better_together_post, privacy: 'public', published_at: 1.day.ago, author:) }
  let(:draft) do
    create(:better_together_post, title: 'Unfinished thought', privacy: 'public', published_at: nil,
                                  creator: author, author:)
  end

  # Platforms outlive browser examples, so the gates and privacy set above must not carry over.
  after { platform.reload.update!(privacy: 'public', feature_gate_rollouts: {}) }

  before do
    author.update!(name: 'Robin Example')
    author.update_columns(privacy: 'private') # rubocop:disable Rails/SkipsModelValidations
  end

  def turn_on_gates
    platform.update!(feature_gate_rollouts: { 'profile_visibility' => 'stable', 'public_profiles' => 'stable' })
  end

  def sign_in_chooser
    capybara_sign_in_user('choice-limits@example.test', 'SecureTest123!@#')
  end

  def visit_signed_out(path)
    Capybara.reset_sessions!
    visit better_together.new_user_session_path(locale:)
    expect(page).to have_field('user[email]', wait: 15)
    visit path
  end

  it 'offers nothing while the platform is off, and changes no setting when turned on (AC-V6, AC-V11)' do
    sign_in_chooser
    visit "#{better_together.settings_path(locale:)}#privacy"
    expect(page).to have_css('#account-tab', wait: 15)
    expect(page).to have_no_css('#privacy-tab')
    expect(page).to have_no_css('#profile-visibility-form', visible: :all)

    turn_on_gates
    page.refresh

    expect(page).to have_css('#profile-visibility-current[data-visibility="private"]', visible: :all, wait: 15)
  end

  it 'gives a platform manager no control that opens another person\'s profile (AC-V7)' do
    turn_on_gates
    capybara_login_as_platform_manager
    visit better_together.edit_person_path(author, locale:)

    expect(page).to have_no_css('select[name="person[privacy]"], input[name="person[privacy]"]', visible: :all)
    expect(author.reload.privacy).to eq('private')
  end

  it 'names an author on the byline until they opt out of credits (AC-V16)' do
    turn_on_gates
    visit_signed_out(better_together.post_path(post_record, locale:))
    expect(page).to have_css('.authors-list', text: 'Robin Example', wait: 15)

    sign_in_chooser
    visit "#{better_together.settings_path(locale:)}#privacy"
    expect(page).to have_css('#privacy.show.active #profile-identity-form', wait: 15)
    check 'profile-identity-anonymous-credits'
    click_button 'profile-identity-save'
    expect(page).to have_checked_field('profile-identity-anonymous-credits', wait: 15)

    visit_signed_out(better_together.post_path(post_record, locale:))
    expect(page).to have_css('.authors-list', wait: 15)
    expect(page).to have_no_css('.authors-list', text: 'Robin Example')
  end

  it 'keeps drafts and the people directory from a signed-out visitor (AC-V20)' do
    turn_on_gates
    author.update_columns(privacy: 'public') # rubocop:disable Rails/SkipsModelValidations
    draft

    visit_signed_out(better_together.person_path(author, locale:))
    expect(page).to have_css('#profile-name', text: 'Robin Example', wait: 15)
    expect(page).to have_no_text('Unfinished thought')

    visit better_together.people_path(locale:)
    expect(page).to have_no_text('Robin Example')
  end
end
