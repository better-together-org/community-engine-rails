# frozen_string_literal: true

# Keeps how the approving session signed in with each code and token, for the ID token.
class AddSignInMethodsToBetterTogetherOauthCredentials < ActiveRecord::Migration[7.2]
  TABLES = %i[better_together_oauth_access_grants better_together_oauth_access_tokens].freeze

  def up
    TABLES.each do |table|
      next unless table_exists?(table)

      add_column table, :sign_in_methods, :string unless column_exists?(table, :sign_in_methods)
    end
  end

  def down
    TABLES.each do |table|
      remove_column table, :sign_in_methods if table_exists?(table) && column_exists?(table, :sign_in_methods)
    end
  end
end
