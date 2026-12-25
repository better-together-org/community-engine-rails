# frozen_string_literal: true

require 'rails_helper'

# Identity (name and picture) is wider than the profile page and the directory listing.
RSpec.describe BetterTogether::PersonPolicy do # rubocop:disable RSpec/SpecFilePathFormat
  let(:viewer) { create(:better_together_user, :confirmed) }
  let(:partner) { create(:better_together_person, privacy: 'private') }
  let(:resolved) { described_class::Scope.new(viewer, BetterTogether::Person).resolve }

  before { configure_host_platform }

  def listed?(user, person)
    described_class::Scope.new(user, BetterTogether::Person).resolve.include?(person)
  end

  def join_platform(status)
    host = BetterTogether::Platform.find_by(host: true)
    BetterTogether::BaselinePlatformMembership.call(person: viewer.person, platform: host)
    host.person_platform_memberships.where(member: viewer.person).find_each { |m| m.update!(status:) }
  end

  def join_community(status)
    create(:better_together_person_community_membership, member: viewer.person.reload, status:,
                                                         joinable: BetterTogether::Platform.find_by(host: true).community)
  end

  def require_approval
    host = BetterTogether::Platform.find_by(host: true)
    host.update!(allow_membership_requests: true)
    host.community.update!(allow_membership_requests: true)
  end

  def converse(*people)
    create(:better_together_conversation, creator: people.first, participants: people)
  end

  context 'with a private person who shares a conversation (AC-V10)' do
    before { converse(viewer.person, partner) }

    it 'gives name and picture, but no profile page and no listing' do
      policy = described_class.new(viewer, partner)

      expect([policy.show_identity?, policy.show?, resolved.include?(partner)]).to eq([true, false, false])
    end

    it 'serves the profile picture only, not other attachments' do
      policy = described_class.new(viewer, partner)

      expect([policy.download_attachment?('profile_image'), policy.download_attachment?('cover_image')])
        .to eq([true, false])
    end

    it 'gives nothing once either person blocks the other' do
      BetterTogether::PersonBlock.create!(blocker: partner, blocked: viewer.person,
                                          platform: BetterTogether::Platform.find_by(host: true))

      expect(described_class.new(viewer, partner).show_identity?).to be(false)
    end
  end

  it 'gives a stranger and a signed-out visitor no identity for a private person' do
    expect([described_class.new(viewer, partner).show_identity?, described_class.new(nil, partner).show_identity?])
      .to eq([false, false])
  end

  context 'when the platform ceiling closes a public profile' do
    let!(:person) { create(:better_together_person, privacy: 'public') }

    before do
      host = BetterTogether::Platform.find_by(host: true)
      host.update!(privacy: 'private')
    end

    it 'does not list the person to signed-out visitors or to members who share no community' do
      anonymous = described_class::Scope.new(nil, BetterTogether::Person).resolve

      expect([anonymous.include?(person), resolved.include?(person)]).to eq([false, false])
    end
  end

  describe 'community profiles belong to platform members (AC-V9)' do
    let!(:person) { create(:better_together_person, privacy: 'community') }
    let(:host) { BetterTogether::Platform.find_by(host: true) }

    before { BetterTogether::BaselinePlatformMembership.call(person:, platform: host) }

    it 'opens and lists them for an active member who shares no community' do
      join_platform('active')

      expect([described_class.new(viewer, person).show?, listed?(viewer, person)]).to eq([true, true])
    end

    it 'treats a pending account and a signed-out visitor the same' do
      join_platform('pending')

      expect([described_class.new(viewer, person).show?, listed?(viewer, person), listed?(nil, person)])
        .to eq([false, false, false])
    end

    it 'treats a join request awaiting approval as signed out, although the platform row is active' do
      require_approval
      join_platform('active')
      join_community('pending')

      expect([described_class.new(viewer, person).show?, listed?(viewer, person)]).to eq([false, false])
    end

    it 'counts a member whose join flow created only the community membership' do
      join_community('active')

      expect(described_class.new(viewer, person).show?).to be(true)
    end

    it 'gives nothing to a suspended platform member' do
      join_platform('suspended')
      join_community('active')

      expect(described_class.new(viewer, person).show?).to be(false)
    end

    it 'lists no profile of a suspended person' do
      join_platform('active')
      host.person_platform_memberships.where(member: person).find_each { |m| m.update!(status: 'suspended') }

      expect([described_class.new(viewer, person).show?, listed?(viewer, person)]).to eq([false, false])
    end

    it 'lists no profile of a person whose join request is waiting' do
      require_approval
      join_platform('active')
      create(:better_together_person_community_membership, member: person.reload, joinable: host.community,
                                                           status: 'pending')

      expect(listed?(viewer, person)).to be(false)
    end

    it 'keeps the baseline row from counting where joining needs approval' do
      join_platform('active')
      require_approval

      expect(described_class.new(viewer, person).show?).to be(false)
    end

    it 'bars someone suspended from the platform community although they belong to another of its communities' do
      join_platform('active')
      join_community('suspended')
      create(:better_together_person_community_membership, member: viewer.person.reload, status: 'active',
                                                           joinable: create(:better_together_community, platform: host))

      expect(described_class.new(viewer, person).show?).to be(false)
    end

    it 'does not read a stray pending row on an open platform as a join request' do
      join_platform('active')
      join_community('pending')

      expect(described_class.new(viewer, person).show?).to be(true)
    end

    it 'lists no unconfirmed sign-up, although its community membership is already active' do
      join_platform('active')
      create(:better_together_person_community_membership, member: person.reload, joinable: host.community,
                                                           status: 'active')
      host.person_platform_memberships.where(member: person).find_each { |m| m.update!(status: 'pending') }

      expect(listed?(viewer, person)).to be(false)
    end

    it 'bars someone removed from the platform whose community membership is still current' do
      join_platform('active')
      join_community('active')
      host.person_platform_memberships.where(member: viewer.person).find_each { |m| m.update!(status: 'ended') }

      expect(described_class.new(viewer, person).show?).to be(false)
    end

    it 'does not let a waiting applicant in through another community they joined' do
      require_approval
      join_platform('active')
      join_community('pending')
      create(:better_together_person_community_membership, member: viewer.person.reload, status: 'active',
                                                           joinable: create(:better_together_community, platform: host))

      expect(described_class.new(viewer, person).show?).to be(false)
    end

    it 'admits a waiting applicant who has been granted a platform role' do
      require_approval
      join_platform('active')
      join_community('pending')
      create(:better_together_person_platform_membership, member: viewer.person.reload, joinable: host, status: 'active')

      create(:better_together_person_community_membership, member: person.reload, joinable: host.community,
                                                           status: 'active')

      expect(described_class.new(viewer, person).show?).to be(true)
    end

    it 'keeps a member whose community role has expired on an open platform' do
      join_platform('active')
      join_community('active')
      viewer.person.person_community_memberships.update_all(starts_at: 2.days.ago, ends_at: 1.day.ago) # rubocop:disable Rails/SkipsModelValidations

      expect(described_class.new(viewer, person).show?).to be(true)
    end
  end
end
