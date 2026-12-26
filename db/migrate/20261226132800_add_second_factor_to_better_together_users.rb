# frozen_string_literal: true

# A second sign-in factor: a code app secret and one-time backup codes. Nobody has one until they enrol.
class AddSecondFactorToBetterTogetherUsers < ActiveRecord::Migration[7.2]
  TABLE = :better_together_users

  def change
    add_column TABLE, :otp_secret, :string, if_not_exists: true
    add_column TABLE, :consumed_timestep, :integer, if_not_exists: true
    add_column TABLE, :otp_required_for_login, :boolean, null: false, default: false, if_not_exists: true
    add_column TABLE, :otp_enabled_at, :datetime, if_not_exists: true
    add_column TABLE, :otp_backup_codes, :string, array: true, if_not_exists: true
  end
end
