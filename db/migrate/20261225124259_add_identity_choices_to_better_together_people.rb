# frozen_string_literal: true

# How a person's name appears to people who are not members: a pseudonym unless they choose to be named.
class AddIdentityChoicesToBetterTogetherPeople < ActiveRecord::Migration[7.2]
  def change
    return unless table_exists?(:better_together_people)

    unless column_exists?(:better_together_people, :identity_disclosure)
      add_column :better_together_people, :identity_disclosure, :string, null: false, default: 'anonymous'
    end

    return if column_exists?(:better_together_people, :anonymous_credits)

    add_column :better_together_people, :anonymous_credits, :boolean, null: false, default: false
  end
end
