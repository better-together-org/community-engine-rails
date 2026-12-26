# frozen_string_literal: true

module BetterTogether
  # Inviting is not handing out roles: more than the member role needs someone who manages the
  # community's roles, or the role the platform already grants to the invitee's trusted email domain.
  # Including models define offered_role and offered_community.
  module InvitationRoleLimit
    def role_within?(person)
      return true if offered_role.blank? || member_role_offered? || trusted_domain_role_offered?

      offered_community.present? && person.is_a?(BetterTogether::Person) &&
        person.permitted_to?('manage_community_roles', offered_community)
    end

    # The role acceptance grants: rechecked then, so an invitation cannot carry more than its inviter may give.
    def granted_role
      offered_role if role_within?(inviter)
    end

    private

    def member_role_offered?
      offered_role.identifier == 'community_member' || offered_role == offered_community&.default_member_role
    end

    def trusted_domain_role_offered?
      platform = offered_community.try(:primary_platform)
      return false unless platform && invitee_email.present?

      BetterTogether::PlatformTrustedDomain.lookup(platform:, email: invitee_email)&.role == offered_role
    end
  end
end
