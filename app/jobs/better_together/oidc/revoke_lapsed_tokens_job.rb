# frozen_string_literal: true

module BetterTogether
  module Oidc
    # Withdraws sign-in tokens when a membership reaches the end date it was given.
    class RevokeLapsedTokensJob < BetterTogether::ApplicationJob
      queue_as :default

      MEMBERSHIPS = {
        'BetterTogether::PersonCommunityMembership' => -> { BetterTogether::PersonCommunityMembership },
        'BetterTogether::PersonPlatformMembership' => -> { BetterTogether::PersonPlatformMembership }
      }.freeze

      def perform(membership_class, membership_id)
        membership = MEMBERSHIPS.fetch(membership_class).call.find_by(id: membership_id)
        # The date may have been moved since this was scheduled; that change scheduled its own run.
        return unless membership&.ends_at && membership.ends_at <= Time.current

        BetterTogether::Oidc::Revocation.revoke_for_membership!(membership)
      end
    end
  end
end
