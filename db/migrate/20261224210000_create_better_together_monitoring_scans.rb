# frozen_string_literal: true

# What was sent to a scanning provider and what came back. No words are stored.
class CreateBetterTogetherMonitoringScans < ActiveRecord::Migration[7.2]
  SCANS = :better_together_monitoring_scans
  UNIQUE = 'index_bt_monitoring_scans_on_record_provider_digest'

  def change
    # The words a reviewer last decided about, so a late verdict cannot undo the decision.
    reports = :better_together_reports
    add_column reports, :reviewed_digest, :string unless column_exists?(reports, :reviewed_digest)
    create_scans unless table_exists?(SCANS)
    add_index SCANS, :platform_id unless index_exists?(SCANS, :platform_id)
    unless foreign_key_exists?(SCANS, column: :platform_id)
      add_foreign_key SCANS, :better_together_platforms, column: :platform_id, on_delete: :cascade
    end
    return if index_name_exists?(SCANS, UNIQUE)

    add_index SCANS, %i[scannable_type scannable_id provider digest], unique: true, name: UNIQUE
  end

  private

  def create_scans
    create_bt_table :monitoring_scans do |t|
      t.uuid :platform_id, null: false
      t.string :scannable_type, null: false
      t.uuid :scannable_id, null: false
      t.string :provider, null: false
      t.string :digest, null: false
      t.string :status, null: false, default: 'pending'
      t.string :category
      t.string :severity
      t.datetime :completed_at
    end
  end
end
