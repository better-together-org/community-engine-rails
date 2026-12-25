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

  it 'refuses when the gate is off for the platform (AC-V8, AC-V11)' do
    host.update!(feature_gate_rollouts: {})

    expect(change('community', accept_agreement: true).error).to eq(:unavailable)
  end

  it 'does not offer public yet' do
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

    it 'lets staff lower visibility (AC-V11)' do
      change('community', accept_agreement: true)

      Current.set(agent: manager) { person.reload.update!(privacy: 'private') }

      expect(person.reload.privacy).to eq('private')
    end
  end
end
