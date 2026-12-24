# frozen_string_literal: true

# A platform's watch list for member-written text, and reports that no person filed.
class CreateBetterTogetherMonitoringRules < ActiveRecord::Migration[7.2]
  RULES = :better_together_monitoring_rules
  REPORTS = :better_together_reports
  RULE_UNIQUE = 'index_bt_monitoring_rules_on_platform_kind_value'
  FLAG_UNIQUE = 'index_bt_reports_on_monitored_record'

  def up
    create_rules
    add_index RULES, :platform_id unless index_exists?(RULES, :platform_id)
    unless foreign_key_exists?(RULES, column: :platform_id)
      add_foreign_key RULES, :better_together_platforms, column: :platform_id, on_delete: :cascade
    end
    unless index_name_exists?(RULES, RULE_UNIQUE)
      add_index RULES, %i[platform_id kind value], unique: true, name: RULE_UNIQUE
    end
    change_reports
  end

  def down
    refuse_to_discard_cases
    remove_index REPORTS, name: FLAG_UNIQUE if index_name_exists?(REPORTS, FLAG_UNIQUE)
    change_column_null REPORTS, :reporter_id, false
    remove_column REPORTS, :monitoring_digest if column_exists?(REPORTS, :monitoring_digest)
    remove_column REPORTS, :source if column_exists?(REPORTS, :source)
    drop_table RULES if table_exists?(RULES)
  end

  private

  # Automated reports carry safety cases: rolling back must not delete that record.
  def refuse_to_discard_cases
    return unless column_exists?(REPORTS, :source)
    return unless select_value("SELECT 1 FROM #{REPORTS} WHERE reporter_id IS NULL LIMIT 1")

    raise ActiveRecord::IrreversibleMigration, 'Automated safety reports exist; remove them and their cases first'
  end

  def create_rules
    return if table_exists?(RULES)

    create_bt_table :monitoring_rules do |t|
      t.uuid :platform_id, null: false
      t.string :kind, null: false
      t.string :value, null: false
      t.string :category, null: false
      t.string :severity, null: false, default: 'low'
      t.boolean :active, null: false, default: true
    end
  end

  def change_reports
    add_column REPORTS, :source, :string, null: false, default: 'person' unless column_exists?(REPORTS, :source)
    add_column REPORTS, :monitoring_digest, :string unless column_exists?(REPORTS, :monitoring_digest)
    change_column_null REPORTS, :reporter_id, true
    return if index_name_exists?(REPORTS, FLAG_UNIQUE)

    add_index REPORTS, %i[reportable_type reportable_id], unique: true, where: "source = 'monitoring'",
                                                          name: FLAG_UNIQUE
  end
end
