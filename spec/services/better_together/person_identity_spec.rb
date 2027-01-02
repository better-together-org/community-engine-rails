# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::PersonIdentity do
  let(:platform) { BetterTogether::Platform.find_by(host: true) || create(:platform, :host) }
  let(:person) { create(:better_together_user, :confirmed).person.tap { |p| p.update!(name: 'Robin Example') } }
  let(:off) { false }

  before do
    Current.platform = platform
    platform.update!(feature_gate_rollouts: platform.feature_gate_rollouts.to_h.merge('public_profiles' => off ? 'off' : 'stable'))
  end

  def identity(**)
    described_class.new(person, **)
  end

  it 'hides nothing while public profiles are off (AC-V6)' do
    platform.update!(feature_gate_rollouts: {})

    expect(identity).to have_attributes(name: 'Robin Example', photo_visible?: true)
  end

  it 'gives signed-out viewers a stable pseudonym with no name or id in it (AC-V15)' do
    expect(identity.name).to eq(identity.pseudonym)
    expect(identity.name).not_to include('Robin')
    expect(identity.pseudonym_dom_id).not_to include(person.id)
    expect(identity.photo_visible?).to be(false)
  end

  it 'shows members the name, and the picture only for community and public profiles (AC-V17)' do
    person.update_columns(privacy: 'private') # rubocop:disable Rails/SkipsModelValidations
    expect(identity(member: true)).to have_attributes(name: 'Robin Example', photo_visible?: false)

    person.update_columns(privacy: 'community') # rubocop:disable Rails/SkipsModelValidations
    expect(identity(member: true).photo_visible?).to be(true)
  end

  it 'shows a conversation partner the name and picture (AC-V10)' do
    expect(identity(context: :conversation)).to have_attributes(name: 'Robin Example', photo_visible?: true)
  end

  it 'names credits unless the person opted out (AC-V16)' do
    expect(identity(context: :credit).name).to eq('Robin Example')

    person.update_columns(anonymous_credits: true) # rubocop:disable Rails/SkipsModelValidations
    expect(identity(context: :credit).name).to eq(identity.pseudonym)
  end

  it 'lets a credit opt-out override the choice to be named, but not a public profile (AC-V16)' do
    person.update_columns(identity_disclosure: 'named', anonymous_credits: true) # rubocop:disable Rails/SkipsModelValidations
    expect(identity(context: :credit).name).to eq(identity.pseudonym)

    person.update_columns(privacy: 'public') # rubocop:disable Rails/SkipsModelValidations
    expect(identity(context: :credit).name).to eq('Robin Example')
  end

  it 'names a person who chose to be named (AC-V14)' do
    person.update_columns(identity_disclosure: 'named') # rubocop:disable Rails/SkipsModelValidations

    expect(identity.name).to eq('Robin Example')
  end

  it 'leaves unclaimed profiles named' do
    unclaimed = create(:better_together_person, name: 'Historic Official')

    expect(described_class.new(unclaimed).name).to eq('Historic Official')
  end

  it 'lets only the person choose to be named (AC-V7)' do
    expect(person.update(identity_disclosure: 'named')).to be(false)

    Current.set(agent: person) { expect(person.update(identity_disclosure: 'named')).to be(true) }
    expect(person.update(identity_disclosure: 'anonymous')).to be(true)
  end

  it 'asks about the host platform when there is no current one (AC-V18)' do
    host = BetterTogether::Platform.find_by(host: true)
    host.update!(feature_gate_rollouts: { 'public_profiles' => 'stable' })
    Current.platform = nil

    expect(described_class.member?(create(:better_together_person))).to be(false)
  end
end
