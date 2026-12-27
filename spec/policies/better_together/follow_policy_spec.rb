# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::FollowPolicy do
  let(:platform) { BetterTogether::Platform.find_by!(host: true) }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:owner) { create(:better_together_user, :confirmed) }
  let(:other) { create(:better_together_user, :confirmed) }
  let(:private_post) do
    create(:better_together_post, platform:, community:, privacy: 'private', published_at: 1.day.ago)
  end
  let(:follow) { BetterTogether::Follow.new(platform:, person: owner.person, followable: private_post) }

  before { Current.platform = platform }

  after { Current.platform = nil }

  it 'lets nobody but the owner see or remove a follow (AC-X2)', :aggregate_failures do
    follow.save!

    expect(described_class.new(owner, follow).show?).to be(true)
    [other, nil, create(:better_together_user, :confirmed, :platform_manager)].each do |user|
      expect(described_class.new(user, follow).show?).to be(false)
      expect(described_class.new(user, follow).destroy?).to be(false)
      expect(described_class::Scope.new(user, BetterTogether::Follow).resolve).not_to include(follow)
    end
  end

  it 'refuses a new follow or mute on what cannot be read, but always allows stopping', :aggregate_failures do
    expect(described_class.new(owner, follow).create?).to be(false)

    follow.state = 'muted'
    expect(described_class.new(owner, follow).create?).to be(false)

    # A follow made while the post was readable can still be muted once it is not.
    follow.state = 'following'
    follow.save!
    follow.state = 'muted'
    expect(described_class.new(owner, follow).update?).to be(true)
  end
end
