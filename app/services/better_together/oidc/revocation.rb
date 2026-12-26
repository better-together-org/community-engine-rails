# frozen_string_literal: true

module BetterTogether
  module Oidc
    # Withdraws sign-in codes and tokens when a person loses the standing that granted them.
    module Revocation
      module_function

      def revoke!(user_id:, applications:)
        [BetterTogether::OauthAccessGrant, BetterTogether::OauthAccessToken].each do |model|
          model.where(resource_owner_id: user_id, application_id: applications.select(:id), revoked_at: nil)
               .update_all(revoked_at: Time.current) # rubocop:disable Rails/SkipsModelValidations
        end
      end

      def revoke_for_membership!(membership)
        user = membership.member&.user
        return unless user
        # Losing one of several roles leaves the person a member.
        return if membership.class.current.where(member_id: membership.member_id, joinable_id: membership.joinable_id)
                            .exists?

        applications = applications_for(membership)
        # Most places have no sign-in app, and a community can lose many members at once.
        revoke!(user_id: user.id, applications:) if applications.exists?
      end

      def applications_for(membership)
        column = membership.is_a?(BetterTogether::PersonPlatformMembership) ? :platform_id : :community_id
        ids = [membership.joinable_id]
        # An app with no platform belongs to the host platform (see OauthApplication#usable_on?).
        ids << nil if column == :platform_id && membership.joinable&.host?
        BetterTogether::OauthApplication.where(column => ids)
      end
    end
  end
end
