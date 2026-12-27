# frozen_string_literal: true

# Keeps how the approving session signed in with each code and token, for the ID token.
class AddSignInMethodsToBetterTogetherOauthCredentials < ActiveRecord::Migration[7.2]
  TABLES = %i[better_together_oauth_access_grants better_together_oauth_access_tokens].freeze

  def up
    TABLES.each { |table| add_column table, :sign_in_methods, :string unless column_exists?(table, :sign_in_methods) }
  end

  def down
    TABLES.each { |table| remove_column table, :sign_in_methods if column_exists?(table, :sign_in_methods) }
  end
end
