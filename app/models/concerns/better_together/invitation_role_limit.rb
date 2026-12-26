# frozen_string_literal: true

module BetterTogether
  # Inviting is not handing out roles: more than the member role needs someone who manages the
  # community's roles. A typed address proves nothing, so a trusted domain role needs the approval on record.
  # Including models define offered_role and offered_community.
  module InvitationRoleLimit
    def role_within?(person)
      return true if offered_role.blank? || member_role_offered?

      offered_community.present? && person.is_a?(BetterTogether::Person) &&
        person.permitted_to?('manage_community_roles', offered_community)
    end

    # The role acceptance grants: rechecked then, so an invitation cannot carry more than its inviter may give.
    def granted_role
      offered_role if role_within?(inviter) || trusted_domain_approval_recorded?
    end

    private

    def member_role_offered?
      offered_role.identifier == 'community_member' || offered_role == offered_community&.default_member_role
    end

    # The server recorded an auto-approval, and the domain still grants that role.
    def trusted_domain_approval_recorded?
      return false unless offered_community && invitee_email.present? && domain_still_grants_role?

      requests = BetterTogether::Joatu::MembershipRequest.where(target: offered_community,
                                                                requestor_email: invitee_email).ids
      return false if requests.empty?

      BetterTogether::TrustedDomainEvent
        .where(event_type: 'membership_request_approved', role_identifier: offered_role.identifier)
        .where(Arel.sql("details ->> 'membership_request_id'").in(requests)) # rubocop:disable BetterTogether/NoRawSqlInQueries
        .exists?
    end

    def domain_still_grants_role?
      platform = offered_community.try(:primary_platform)
      platform.present? &&
        BetterTogether::PlatformTrustedDomain.lookup(platform:, email: invitee_email)&.role == offered_role
    end
  end
end
