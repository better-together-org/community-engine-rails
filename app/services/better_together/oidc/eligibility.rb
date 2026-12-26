# frozen_string_literal: true

module BetterTogether
  module Oidc
    # May this person sign in to this client here? One answer for authorize, token and userinfo.
    class Eligibility
      # Why not, as a symbol, or nil when the person may sign in.
      def self.refusal(user:, application:, platform:)
        new(user:, application:, platform:).refusal
      end

      def initialize(user:, application:, platform:)
        @user = user
        @application = application
        @platform = platform
      end

      def refusal
        client_refusal || account_refusal || membership_refusal
      end

      private

      attr_reader :user, :application, :platform

      def client_refusal
        return :provider_off unless platform&.identity_provider_available?
        return :wrong_platform unless application&.usable_on?(platform)

        :not_registered unless registered_for_sign_in?
      end

      # Sign-in needs the client to have registered the identity scopes, not merely asked for them.
      def registered_for_sign_in?
        application.scopes.to_a.intersect?(BetterTogether::OauthApplication::IDENTITY_SCOPES)
      end

      def account_refusal
        return :no_account unless user&.person
        return :unconfirmed unless user.confirmed?

        :locked if user.try(:access_locked?)
      end

      def membership_refusal
        return :suspended if suspended_on_platform?
        return :agreements if agreements_outstanding?

        :not_a_member unless community_member?
      end

      def suspended_on_platform?
        memberships = BetterTogether::PersonPlatformMembership.where(joinable_id: platform.id, member: user.person)
        memberships.where(status: 'suspended').exists? && !memberships.current.exists?
      end

      def agreements_outstanding?
        BetterTogether::ChecksRequiredAgreements.person_has_unaccepted_required_agreements?(user.person)
      end

      # A client limited to a community admits only that community's active members.
      def community_member?
        return true if application.community_id.blank?

        BetterTogether::PersonCommunityMembership.current
                                                 .where(joinable_id: application.community_id, member: user.person)
                                                 .exists?
      end
    end
  end
end
