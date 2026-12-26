# frozen_string_literal: true

require 'rails_helper'

# Inviting is not the same as handing out roles.
RSpec.describe 'Invitation role limits', :as_user do
  let(:community) { create(:better_together_community, privacy: 'public') }
  let(:inviter) { BetterTogether::User.find_by(email: 'user@example.test').person }
  let(:organizer_role) { role('community_organizer') }

  def role(identifier)
    BetterTogether::Role.find_default(identifier, platform: community.platform)
  end

  def hold(identifier)
    community.person_community_memberships.create!(member: inviter, role: role(identifier), status: 'active')
  end

  def invite(email, with_role)
    post better_together.community_invitations_path(community_id: community.slug, locale: I18n.default_locale),
         params: { invitation: { invitee_email: email, role_id: with_role&.id } }
  end

  def invitation(with_role)
    BetterTogether::CommunityInvitation.create!(invitable: community, inviter:, invitee_email: 'b@example.test',
                                                role: with_role, locale: 'en', status: 'pending',
                                                valid_from: Time.current)
  end

  it 'lets a contributor invite members but not organizers', :aggregate_failures do
    hold('community_contributor')

    expect { invite('a@example.test', organizer_role) }.not_to change(BetterTogether::CommunityInvitation, :count)
    expect { invite('a@example.test', role('community_member')) }
      .to change(BetterTogether::CommunityInvitation, :count).by(1)
  end

  it 'lets an organizer invite an organizer' do
    hold('community_organizer')

    expect { invite('a@example.test', organizer_role) }.to change(BetterTogether::CommunityInvitation, :count).by(1)
  end

  it 'grants only the member role on an invitation whose inviter may not give more', :aggregate_failures do
    person = create(:better_together_person)
    invitation(organizer_role).accept!(invitee_person: person)

    expect(community.person_community_memberships.where(member: person).map(&:role)).to eq([role('community_member')])
  end

  it 'does not let platform member managers offer community roles they could not grant', :aggregate_failures do
    record = BetterTogether::PlatformInvitation.new(invitable: community.platform, inviter:,
                                                    community_role: organizer_role)

    expect(record.role_within?(inviter)).to be(false)
    expect(record.granted_role).to be_nil
  end

  describe 'a trusted domain with a role above member' do
    let(:community) { BetterTogether::Platform.find_by(host: true).community }

    before do
      community.platform.person_platform_memberships.create!(member: create(:better_together_person), status: 'active',
                                                             role: role('platform_manager'))
      create(:platform_trusted_domain, platform: community.platform, domain: 'trusted.example',
                                       role: role('community_facilitator'), role_ceiling_confirmed: true)
    end

    it 'keeps that role on the invitation an approved request sends' do
      create(:better_together_joatu_membership_request, target: community, requestor_email: 'ann@trusted.example')
      sent = BetterTogether::CommunityInvitation.find_by!(invitee_email: 'ann@trusted.example')

      expect(sent.granted_role).to eq(role('community_facilitator'))
    end

    it 'withdraws it once the domain is removed' do
      create(:better_together_joatu_membership_request, target: community, requestor_email: 'ann@trusted.example')
      BetterTogether::PlatformTrustedDomain.where(domain: 'trusted.example').destroy_all

      expect(BetterTogether::CommunityInvitation.find_by!(invitee_email: 'ann@trusted.example').granted_role).to be_nil
    end

    it 'does not give it to someone who only types such an address', :aggregate_failures do
      hold('community_contributor')
      typed = BetterTogether::CommunityInvitation.new(invitable: community, inviter:,
                                                      invitee_email: 'any@trusted.example',
                                                      role: role('community_facilitator'))

      expect(typed.role_within?(inviter)).to be(false)
      expect(typed.granted_role).to be_nil
    end
  end

  describe 'the host community role at sign-up' do
    let(:setup) do
      host = BetterTogether::Community.find_by(host: true)
      Class.new do
        include BetterTogether::InvitationUserSetup

        attr_accessor :community_invitation, :event_invitation

        define_method(:helpers) { Struct.new(:host_community).new(host) }
        def assign(invitation) = (@community_invitation = invitation)
        def assign_event(invitation) = (@event_invitation = invitation)
      end.new
    end

    it "ignores an event invitation's role" do
      setup.assign_event(BetterTogether::EventInvitation.new(role: organizer_role))

      expect(setup.send(:determine_community_role_from_invitations)&.identifier).to eq('community_member')
    end

    it "ignores another community's invitation role" do
      hold('community_organizer')
      setup.assign(invitation(organizer_role))

      expect(setup.send(:determine_community_role_from_invitations)&.identifier).to eq('community_member')
    end
  end
end
