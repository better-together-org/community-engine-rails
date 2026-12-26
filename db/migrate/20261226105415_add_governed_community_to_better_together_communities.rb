# frozen_string_literal: true

# Lets a governing body (a board or committee) say which community it governs.
class AddGovernedCommunityToBetterTogetherCommunities < ActiveRecord::Migration[7.2]
  def up
    return if column_exists?(:better_together_communities, :governed_community_id)

    add_reference :better_together_communities, :governed_community,
                  type: :uuid,
                  index: { name: 'index_bt_communities_on_governed_community_id' },
                  foreign_key: { to_table: :better_together_communities, on_delete: :nullify }
  end

  def down
    return unless column_exists?(:better_together_communities, :governed_community_id)

    remove_reference :better_together_communities, :governed_community,
                     foreign_key: { to_table: :better_together_communities }
  end
end
