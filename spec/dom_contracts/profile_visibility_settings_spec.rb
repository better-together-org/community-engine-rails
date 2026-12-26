# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Profile visibility settings DOM contract', :no_auth, type: :request do
  let(:locale) { I18n.default_locale }
  let(:password) { 'SecureTest123!@#' }
  let(:user) { create(:better_together_user, :confirmed, password:) }

  before do
    configure_host_platform.update!(feature_gate_rollouts: { 'profile_visibility' => 'stable', 'public_profiles' => 'stable' })
    user.person.update_columns(privacy: 'private') # rubocop:disable Rails/SkipsModelValidations
    login(user.email, password)
  end

  it 'keeps the ids that specs and screenshots target' do
    get better_together.settings_path(locale:)
    page = Nokogiri::HTML(response.body)

    ids = %w[privacy-tab privacy profile-visibility-settings profile-visibility-current profile-visibility-form
             profile-visibility-choice-private profile-visibility-choice-community profile-visibility-choice-public
             profile-visibility-preview
             profile-visibility-agreement accept_agreement profile-visibility-save]
    expect(ids.reject { |id| page.at_css("##{id}") }).to be_empty
  end

  it 'keeps the name settings ids' do
    get better_together.settings_path(locale:)
    page = Nokogiri::HTML(response.body)

    ids = %w[profile-identity-settings profile-identity-intro profile-identity-pseudonym profile-identity-form
             profile-identity-choice-anonymous profile-identity-choice-named profile-identity-anonymous-credits
             profile-identity-agreement profile-identity-accept profile-identity-save]
    expect(ids.reject { |id| page.at_css("##{id}") }).to be_empty
  end

  it 'keeps the profile form entry' do
    get better_together.edit_person_path(user.person, locale:)

    expect(Nokogiri::HTML(response.body).at_css('#profile-form-visibility a[href$="#privacy"]')).to be_present
  end
end
