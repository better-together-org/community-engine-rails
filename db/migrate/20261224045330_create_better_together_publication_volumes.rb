# frozen_string_literal: true

class CreateBetterTogetherPublicationVolumes < ActiveRecord::Migration[7.2]
  def up
    return if table_exists?(:better_together_publication_volumes)

    create_bt_table :publication_volumes do |t|
      t.references :publication, type: :uuid, null: false, index: { name: 'by_publication_volumes_publication' },
                                 foreign_key: { to_table: :better_together_publications }
      t.integer :number, null: false
      t.integer :year
      t.bt_references :platform, null: false, index: { name: 'by_publication_volumes_platform' }

      t.index %i[publication_id number], unique: true, name: 'idx_bt_publication_volumes_on_number'
    end
  end

  def down
    drop_table :better_together_publication_volumes if table_exists?(:better_together_publication_volumes)
  end
end
