# frozen_string_literal: true

class CreateBetterTogetherPublicationArticles < ActiveRecord::Migration[7.2]
  def up
    return if table_exists?(:better_together_publication_articles)

    create_bt_table :publication_articles do |t|
      t.references :publication_issue, type: :uuid, null: false, index: { name: 'by_publication_articles_publication_issue' },
                                       foreign_key: { to_table: :better_together_publication_issues }
      t.string :identifier, null: false, limit: 100
      t.integer :start_page
      t.integer :position, null: false, default: 0
      t.bt_references :platform, null: false, index: { name: 'by_publication_articles_platform' }

      t.index %i[platform_id identifier], unique: true, name: 'idx_bt_publication_articles_on_platform_identifier'
    end
  end

  def down
    drop_table :better_together_publication_articles if table_exists?(:better_together_publication_articles)
  end
end
