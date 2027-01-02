# frozen_string_literal: true

# Keeps the sign-in time of the approving session with each code and token.
class AddAuthTimeToBetterTogetherOauthCredentials < ActiveRecord::Migration[7.2]
  TABLES = %i[better_together_oauth_access_grants better_together_oauth_access_tokens].freeze

  def up
    TABLES.each { |table| add_column table, :auth_time, :bigint unless column_exists?(table, :auth_time) }
  end

  def down
    TABLES.each { |table| remove_column table, :auth_time if column_exists?(table, :auth_time) }
  end
end
