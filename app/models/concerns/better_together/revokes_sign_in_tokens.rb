# frozen_string_literal: true

module BetterTogether
  # For memberships: ending, suspending or deleting one withdraws the tokens it allowed.
  module RevokesSignInTokens
    extend ActiveSupport::Concern

    included do
      # Two method names: registering one name twice would replace the first callback.
      after_update_commit :revoke_sign_in_tokens_on_lapse, if: :lapsed_by_this_change?
      after_destroy_commit :revoke_sign_in_tokens
      after_commit :schedule_sign_in_token_expiry, on: %i[create update], if: :saved_change_to_ends_at?
    end

    private

    def lapsed_by_this_change?
      (saved_change_to_status? && status != 'active') || term_no_longer_covers_now?
    end

    def term_no_longer_covers_now?
      (saved_change_to_ends_at? && ends_at.present? && ends_at <= Time.current) ||
        (saved_change_to_starts_at? && starts_at.present? && starts_at > Time.current)
    end

    # Nothing is saved when an end date arrives, so the withdrawal is scheduled for it.
    def schedule_sign_in_token_expiry
      return unless ends_at&.future?

      BetterTogether::Oidc::RevokeLapsedTokensJob.set(wait_until: ends_at).perform_later(self.class.name, id)
    end

    def revoke_sign_in_tokens_on_lapse
      revoke_sign_in_tokens
    end

    def revoke_sign_in_tokens
      BetterTogether::Oidc::Revocation.revoke_for_membership!(self)
    end
  end
end
