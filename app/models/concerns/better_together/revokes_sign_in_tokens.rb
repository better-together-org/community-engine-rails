# frozen_string_literal: true

module BetterTogether
  # For memberships: ending, suspending or deleting one withdraws the tokens it allowed.
  module RevokesSignInTokens
    extend ActiveSupport::Concern

    included do
      after_save :withdraw_sign_in_tokens_for_this_save
      after_destroy_commit :revoke_sign_in_tokens
    end

    private

    # Read the changes on each save: after_commit would only see the last save's.
    def withdraw_sign_in_tokens_for_this_save
      lapsed = !previously_new_record? && lapsed_by_this_change?
      expiry = newly_set_future_end
      return unless lapsed || expiry

      ActiveRecord.after_all_transactions_commit do
        revoke_sign_in_tokens if lapsed
        schedule_sign_in_token_expiry(expiry) if expiry
      end
    end

    def newly_set_future_end
      ends_at if saved_change_to_ends_at? && ends_at&.future?
    end

    def lapsed_by_this_change?
      (saved_change_to_status? && status != 'active') || term_no_longer_covers_now?
    end

    def term_no_longer_covers_now?
      (saved_change_to_ends_at? && ends_at.present? && ends_at <= Time.current) ||
        (saved_change_to_starts_at? && starts_at.present? && starts_at > Time.current)
    end

    # Nothing is saved when an end date arrives, so the withdrawal is scheduled for just after it.
    def schedule_sign_in_token_expiry(time)
      BetterTogether::Oidc::RevokeLapsedTokensJob.set(wait_until: time + 1.second).perform_later(self.class.name, id)
    end

    def revoke_sign_in_tokens
      BetterTogether::Oidc::Revocation.revoke_for_membership!(self)
    end
  end
end
