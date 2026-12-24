# frozen_string_literal: true

class CreateBetterTogetherPublicationIssues < ActiveRecord::Migration[7.2]
  def up
    return if table_exists?(:better_together_publication_issues)

    create_bt_table :publication_issues do |t|
      t.references :publication_volume, type: :uuid, null: false, index: { name: 'by_publication_issues_publication_volume' },
                                        foreign_key: { to_table: :better_together_publication_volumes }
      t.references :upload, type: :uuid, null: true, index: { name: 'by_publication_issues_upload' },
                            foreign_key: { to_table: :better_together_uploads, on_delete: :nullify }
      t.integer :number, null: false
      t.date :issue_date
      t.integer :page_count
      t.datetime :published_at, index: { name: 'by_publication_issues_published_at' }
      t.bt_privacy
      t.bt_references :platform, null: false, index: { name: 'by_publication_issues_platform' }

      t.index %i[publication_volume_id number], unique: true, name: 'idx_bt_publication_issues_on_number'
    end
  end

  def down
    drop_table :better_together_publication_issues if table_exists?(:better_together_publication_issues)
  end
end
