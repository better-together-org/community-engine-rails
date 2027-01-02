# frozen_string_literal: true

class CreateBetterTogetherPublications < ActiveRecord::Migration[7.2]
  def up
    return if table_exists?(:better_together_publications)

    create_bt_table :publications do |t|
      t.string :identifier, null: false, limit: 100
      t.references :community, type: :uuid, null: false, index: { name: 'by_publications_community' },
                               foreign_key: { to_table: :better_together_communities }
      t.datetime :published_at, index: { name: 'by_publications_published_at' }
      t.bt_privacy
      t.bt_references :platform, null: false, index: { name: 'by_publications_platform' }

      t.index %i[platform_id identifier], unique: true, name: 'idx_bt_publications_on_platform_identifier'
    end
  end

  def down
    drop_table :better_together_publications if table_exists?(:better_together_publications)
  end
end
