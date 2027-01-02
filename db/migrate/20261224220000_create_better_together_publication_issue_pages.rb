# frozen_string_literal: true

class CreateBetterTogetherPublicationIssuePages < ActiveRecord::Migration[7.2]
  def up
    return if table_exists?(:better_together_publication_issue_pages)

    create_bt_table :publication_issue_pages do |t|
      t.references :publication_issue, type: :uuid, null: false, index: false,
                                       foreign_key: { to_table: :better_together_publication_issues }
      t.integer :number, null: false
      t.bt_references :platform, null: false, index: { name: 'by_publication_issue_pages_platform' }

      t.index %i[publication_issue_id number], unique: true, name: 'idx_bt_publication_issue_pages_on_issue_number'
    end
  end

  def down
    drop_table :better_together_publication_issue_pages if table_exists?(:better_together_publication_issue_pages)
  end
end
