# frozen_string_literal: true

# A reply token may belong to a person, or to the address of someone without an account.
class AllowGuestAddressesOnInboundEmailReplyTokens < ActiveRecord::Migration[7.2]
  TABLE = :better_together_inbound_email_reply_tokens

  def change
    add_column TABLE, :guest_email, :string unless column_exists?(TABLE, :guest_email)
    change_column_null TABLE, :recipient_id, true
  end
end
