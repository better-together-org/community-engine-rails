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
        return unless membership&.ends_at
        return run_again_at(membership, membership_class) if membership.ends_at > Time.current

        BetterTogether::Oidc::Revocation.revoke_for_membership!(membership)
      end

      private

      # Clocks differ between hosts: a run that arrives a moment early tries again rather than giving up.
      def run_again_at(membership, membership_class)
        return if membership.ends_at > 1.minute.from_now

        self.class.set(wait_until: membership.ends_at + 1.second).perform_later(membership_class, membership.id)
      end
    end
  end
end
