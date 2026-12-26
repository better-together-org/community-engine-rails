# frozen_string_literal: true

module BetterTogether
  # For memberships: ending, suspending or deleting one withdraws the tokens it allowed.
  module RevokesSignInTokens
    extend ActiveSupport::Concern

    included do
      # Two method names: registering one name twice would replace the first callback.
      after_update_commit :revoke_sign_in_tokens_on_lapse, if: :lapsed_by_this_change?
      after_destroy_commit :revoke_sign_in_tokens
    end

    private

    def lapsed_by_this_change?
      return true if saved_change_to_status? && status != 'active'

      saved_change_to_ends_at? && ends_at.present? && ends_at <= Time.current
    end

    def revoke_sign_in_tokens_on_lapse
      revoke_sign_in_tokens
    end

    def revoke_sign_in_tokens
      # Losing one of several roles leaves the person a member.
      return if self.class.current.where(member_id:, joinable_id:).exists?

      BetterTogether::Oidc::Revocation.revoke_for_membership!(self)
    end
  end
end
