# frozen_string_literal: true

module BetterTogether
  # For memberships: ending, suspending or deleting one withdraws the tokens it allowed.
  module RevokesSignInTokens
    extend ActiveSupport::Concern

    included do
      after_update_commit :revoke_sign_in_tokens, if: -> { saved_change_to_status? && status != 'active' }
      after_destroy_commit :revoke_sign_in_tokens
    end

    private

    def revoke_sign_in_tokens
      BetterTogether::Oidc::Revocation.revoke_for_membership!(self)
    end
  end
end
