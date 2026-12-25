# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::ProfileVisibility::Change do
  let(:user) { create(:better_together_user, :confirmed) }
  let(:person) { user.person }
  let(:host) { BetterTogether::Platform.find_by(host: true) }

  before do
    configure_host_platform
    host.update!(feature_gate_rollouts: { 'profile_visibility' => 'stable' })
    Current.platform = host
    person.update_columns(privacy: 'private') # rubocop:disable Rails/SkipsModelValidations
  end

  def change(privacy, actor: person, **)
    described_class.call(person:, privacy:, actor:, **)
  end

  it 'refuses to open a profile without the agreement, and changes nothing (AC-V3)' do
    result = change('community')

    expect([result.error, person.reload.privacy]).to eq([:agreement_required, 'private'])
  end

  it 'opens it once the agreement is accepted, and records the acceptance (AC-V3)' do
    result = change('community', accept_agreement: '1')

    expect([result.success?, person.reload.privacy, BetterTogether::ProfileVisibility.agreement_accepted?(person)])
      .to eq([true, 'community', true])
  end

  it 'returns to private without any agreement step' do
    change('community', accept_agreement: true)

    expect([change('private').success?, person.reload.privacy]).to eq([true, 'private'])
  end

  it 'keeps the first acceptance date when the profile is opened again' do
    change('community', accept_agreement: true)
    first = BetterTogether::ProfileVisibility.agreement.latest_acceptance_for(person).accepted_at
    change('private')

    travel_to(1.day.from_now) { change('community', accept_agreement: true) }

    expect(BetterTogether::ProfileVisibility.agreement.latest_acceptance_for(person).accepted_at).to eq(first)
  end

  it 'still goes private when the personal community no longer passes validation' do
    change('community', accept_agreement: true)
    person.community.update_columns(privacy: 'community', identifier: '') # rubocop:disable Rails/SkipsModelValidations

    expect([change('private').success?, person.community.reload.privacy]).to eq([true, 'private'])
  end

  it 'lowers the personal community with the profile' do
    person.community.update_columns(privacy: 'community') # rubocop:disable Rails/SkipsModelValidations
    person.update_columns(privacy: 'community') # rubocop:disable Rails/SkipsModelValidations

    change('private')

    expect(person.community.reload.privacy).to eq('private')
  end

  it 'does not open the personal community, which would list it' do
    change('community', accept_agreement: true)

    expect(person.community.reload.privacy).to eq('private')
  end

  it 'refuses anyone else (AC-V7)' do
    other = create(:better_together_user, :confirmed).person

    expect(change('community', actor: other, accept_agreement: true).error).to eq(:not_allowed)
  end

  it 'refuses to open a profile when the gate is off for the platform (AC-V8, AC-V11)' do
    host.update!(feature_gate_rollouts: {})

    expect(change('community', accept_agreement: true).error).to eq(:unavailable)
  end

  it 'still returns a profile to private when the gate has been turned off' do
    change('community', accept_agreement: true)
    host.update!(feature_gate_rollouts: {})

    expect([change('private').success?, person.reload.privacy]).to eq([true, 'private'])
  end

  it 'builds a missing agreement in English while the member is the acting agent' do
    BetterTogether::Agreement.where(identifier: 'profile_publishing_agreement').destroy_all

    Current.set(agent: person) { I18n.with_locale(:fr) { change('community', accept_agreement: true) } }

    built = BetterTogether::Agreement.find_by!(identifier: 'profile_publishing_agreement')
    expect(I18n.with_locale(:en) { built.title }).to eq('Profile Publishing Agreement')
  end

  it 'offers public only when its own gate is on (AC-V13)' do
    host.update!(feature_gate_rollouts: { 'profile_visibility' => 'stable', 'public_profiles' => 'stable' })

    expect([change('public', accept_agreement: true).success?, person.reload.privacy]).to eq([true, 'public'])
  end

  it 'does not offer public without that gate (AC-V8)' do
    expect(change('public', accept_agreement: true).error).to eq(:unknown_level)
  end

  describe 'every other write path' do
    let(:manager) { create(:better_together_user, :confirmed).person }

    it 'cannot open a claimed profile for someone else, even after they once agreed (AC-V7)' do
      change('community', accept_agreement: true)
      change('private')

      Current.set(agent: manager) { person.update(privacy: 'community') }

      expect(person.reload.privacy).to eq('private')
    end

    it 'cannot open one with no actor and no agreement, as from a job or console' do
      expect(Current.set(agent: nil) { person.update(privacy: 'community') }).to be(false)
    end

    it 'cannot reopen one from a job after the person agreed and went private' do
      change('community', accept_agreement: true)
      change('private')

      Current.set(agent: nil) { person.update(privacy: 'community') }

      expect(person.reload.privacy).to eq('private')
    end

    it 'cannot open the profile of someone who has not confirmed their email yet' do
      user.update_columns(confirmed_at: nil) # rubocop:disable Rails/SkipsModelValidations

      expect(Current.set(agent: manager) { person.reload.update(privacy: 'community') }).to be(false)
    end

    it 'lets staff lower a public profile although neither accepted the content agreement' do
      person.update_columns(privacy: 'public') # rubocop:disable Rails/SkipsModelValidations
      person.community.update_columns(privacy: 'public') # rubocop:disable Rails/SkipsModelValidations

      Current.set(agent: manager) { person.reload.update!(privacy: 'community') }

      expect(person.community.reload.privacy).to eq('community')
    end

    it 'lets staff lower visibility (AC-V11)' do
      change('community', accept_agreement: true)

      Current.set(agent: manager) { person.reload.update!(privacy: 'private') }

      expect(person.reload.privacy).to eq('private')
    end
  end
end
