# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Profile visibility settings', :no_auth do
  let(:locale) { I18n.default_locale }
  let(:password) { 'SecureTest123!@#' }
  let!(:platform) { configure_host_platform }
  let(:user) { create(:better_together_user, :confirmed, password:) }
  let(:person) { user.person }
  let(:path) { better_together.settings_profile_visibility_path(locale:) }

  def rollout(value)
    platform.update!(feature_gate_rollouts: value ? { 'profile_visibility' => value } : {})
  end

  before do
    person.update_columns(privacy: 'private') # rubocop:disable Rails/SkipsModelValidations
    login(user.email, password)
  end

  context 'with the gate on' do
    before { rollout('stable') }

    it 'offers both levels and shows the current one (AC-V1)' do
      get better_together.settings_path(locale:)

      expect(response.body).to include('profile-visibility-choice-private', 'profile-visibility-choice-community',
                                       'data-visibility="private"')
    end

    it 'keeps the choice and changes nothing without the agreement (AC-V3, AC-V5)' do
      patch path, params: { privacy: 'community' }

      expect([response.status, person.reload.privacy]).to eq([422, 'private'])
      page = Nokogiri::HTML(response.body)
      expect(page.at_css('#profile-visibility-error')).to be_present
      expect(page.at_css('#profile-visibility-choice-community')['checked']).to be_present
    end

    it 'saves with the agreement and returns to private without it (AC-V3, AC-V4)' do
      patch path, params: { privacy: 'community', accept_agreement: '1' }
      opened = person.reload.privacy
      patch path, params: { privacy: 'private' }

      expect([opened, person.reload.privacy]).to eq(%w[community private])
      expect(response).to redirect_to(better_together.settings_path(locale:, anchor: 'privacy'))
    end

    it 'refuses a level it does not offer (AC-V5)' do
      patch path, params: { privacy: 'public', accept_agreement: '1' }

      expect([response.status, person.reload.privacy]).to eq([422, 'private'])
    end

    it 'asks for the agreement only when saving could open the profile' do
      person.update_columns(privacy: 'community') # rubocop:disable Rails/SkipsModelValidations

      get better_together.settings_path(locale:)

      expect(response.body).not_to include('profile-visibility-agreement')
    end

    it 'says why nothing is selected for a level it does not offer' do
      person.update_columns(privacy: 'public') # rubocop:disable Rails/SkipsModelValidations

      get better_together.settings_path(locale:)

      expect(response.body).to include('profile-visibility-not-offered', 'profile-visibility-make-private')
    end

    it 'sends a reload after a failed save back to the privacy tab' do
      get path

      expect(response).to redirect_to(better_together.settings_path(locale:, anchor: 'privacy'))
    end

    it 'says that public contact details follow the profile (AC-V2)' do
      get better_together.settings_path(locale:)

      expect(response.body).to include('profile-visibility-contact-note')
    end

    it 'ignores any attempt to name another person (AC-V7)' do
      other = create(:better_together_user, :confirmed).person
      other.update_columns(privacy: 'private') # rubocop:disable Rails/SkipsModelValidations

      patch path, params: { privacy: 'community', accept_agreement: '1', id: other.id, person_id: other.id }

      expect(other.reload.privacy).to eq('private')
    end
  end

  context 'with public profiles on' do
    before do
      platform.update!(feature_gate_rollouts: { 'profile_visibility' => 'stable', 'public_profiles' => 'stable' })
    end

    it 'offers public (AC-V13)' do
      get better_together.settings_path(locale:)

      expect(response.body).to include('profile-visibility-choice-public')
    end

    it 'warns when a private platform would hide a public profile (AC-V13)' do
      platform.update!(privacy: 'private')

      get better_together.settings_path(locale:)

      notice = Nokogiri::HTML(response.body).at_css('#profile-visibility-settings [data-privacy-ceiling]')
      expect(notice['data-privacy-ceiling-source']).to eq('platform')
    end

    it 'does not warn on a public platform although the personal community is private (AC-V13)' do
      platform.update!(privacy: 'public')

      get better_together.settings_path(locale:)

      expect(Nokogiri::HTML(response.body).at_css('#profile-visibility-settings [data-privacy-ceiling]')).to be_nil
    end

    it 'says invited people can see a public profile on a private platform (AC-V2, AC-V13)' do
      platform.update!(privacy: 'private')

      get better_together.settings_path(locale:)

      expect(response.body).to include('people invited to it', 'Only people holding an invitation')
      expect(response.body).not_to include('Anyone on the web can open your profile.')
    end

    it 'does not create a calendar when a signed-out visitor opens a public profile' do
      platform.update!(privacy: 'public')
      person.update_columns(privacy: 'public') # rubocop:disable Rails/SkipsModelValidations
      logout

      expect { get better_together.person_path(person, locale:) }.not_to change(BetterTogether::Calendar, :count)
      expect(response).to have_http_status(:ok)
    end

    it 'saves public and leaves the personal community unlisted (AC-V13)' do
      patch path, params: { privacy: 'public', accept_agreement: '1' }

      expect([person.reload.privacy, person.community.reload.privacy]).to eq(%w[public private])
    end
  end

  context 'with the gate off (AC-V8)' do
    before { rollout(nil) }

    it 'shows no control on settings or the profile form' do
      get better_together.settings_path(locale:)
      settings = response.body
      get better_together.edit_person_path(person, locale:)

      expect(settings).not_to include('privacy-tab')
      expect(response.body).not_to include('profile-form-visibility')
    end

    it 'refuses a crafted request' do
      patch path, params: { privacy: 'community', accept_agreement: '1' }

      expect([response.status, person.reload.privacy]).to eq([403, 'private'])
    end

    it 'keeps the way back after the agreement they accepted is superseded' do
      rollout('stable')
      patch path, params: { privacy: 'community', accept_agreement: '1' }
      rollout(nil)
      allow(BetterTogether::ProfileVisibility).to receive(:agreement_accepted?).and_return(false)

      get better_together.settings_path(locale:)

      expect(response.body).to include('profile-visibility-make-private')
    end

    it 'still offers the way back to private to someone who opened their profile' do
      rollout('stable')
      patch path, params: { privacy: 'community', accept_agreement: '1' }
      rollout(nil)

      get better_together.settings_path(locale:)

      expect(response.body).to include('profile-visibility-make-private')
      expect(response.body).not_to include('profile-visibility-form')
    end
  end
end
