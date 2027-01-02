# frozen_string_literal: true

# Requests to turn off the second factor of someone who is locked out. Each one waits before it takes effect.
class CreateBetterTogetherMfaResetRequests < ActiveRecord::Migration[7.2]
  def up
    return if table_exists?(:better_together_mfa_reset_requests)

    create_bt_table :mfa_reset_requests do |t|
      t.bt_references :platform, null: false, index: { name: 'idx_bt_mfa_resets_platform' }
      t.bt_references :subject, null: false, target_table: :better_together_people,
                                index: { name: 'idx_bt_mfa_resets_subject' }
      t.bt_references :requested_by, null: true, target_table: :better_together_people,
                                     index: { name: 'idx_bt_mfa_resets_requester' }
      t.bt_references :cancelled_by, null: true, target_table: :better_together_people,
                                     index: { name: 'idx_bt_mfa_resets_canceller' }
      t.string :status, null: false, default: 'pending'
      t.text :identity_check, null: false
      t.datetime :execute_after, null: false
      t.datetime :resolved_at
    end

    add_index :better_together_mfa_reset_requests, :subject_id, unique: true, where: "status = 'pending'",
                                                                name: 'idx_bt_mfa_resets_pending'
  end

  def down
    drop_table :better_together_mfa_reset_requests if table_exists?(:better_together_mfa_reset_requests)
  end
end
