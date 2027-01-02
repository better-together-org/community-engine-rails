# frozen_string_literal: true

# Official hazard warnings: configured sources, the alerts each source currently
# reports, and which settlements a source covers.
class CreateBetterTogetherHazardAlerts < ActiveRecord::Migration[7.1]
  def change
    create_sources
    create_alerts
    create_coverages
  end

  private

  def create_sources
    return if table_exists?(:better_together_hazard_alerts_sources)

    create_bt_table :sources, prefix: :better_together_hazard_alerts do |t|
      t.bt_identifier
      t.string :provider_key, null: false
      t.jsonb :config, null: false, default: {}
      t.boolean :enabled, null: false, default: true
      t.datetime :last_success_at
      t.datetime :last_error_at
      t.text :last_error
    end
  end

  def create_alerts
    return if table_exists?(:better_together_hazard_alerts_alerts)

    create_bt_table :alerts, prefix: :better_together_hazard_alerts do |t|
      t.bt_references :source, table_prefix: 'better_together_hazard_alerts',
                               index: { name: 'bt_hazard_alert_by_source' }
      alert_columns(t)
      alert_indexes(t)
    end
  end

  def alert_columns(table)
    table.string :external_key, null: false
    %i[category event_code severity urgency certainty level_key default_language official_url area_checksum]
      .each { |name| table.string name }
    table.jsonb :texts, null: false, default: {}
    table.jsonb :area_codes, null: false, default: []
    table.multi_polygon :area, geographic: true
    %i[issued_at effective_at ends_at expires_at ended_at last_seen_at].each { |name| table.datetime name }
  end

  def alert_indexes(table)
    table.index %i[source_id external_key], unique: true, where: 'ended_at IS NULL',
                                            name: 'bt_hazard_alert_one_active'
    table.index :ended_at, name: 'bt_hazard_alert_by_ended_at'
    table.index :area, using: :gist, name: 'bt_hazard_alert_by_area'
  end

  def create_coverages
    return if table_exists?(:better_together_hazard_alerts_coverages)

    create_bt_table :coverages, prefix: :better_together_hazard_alerts do |t|
      t.bt_references :source, table_prefix: 'better_together_hazard_alerts',
                               index: { name: 'bt_hazard_coverage_by_source' }
      t.bt_references :settlement, target_table: :better_together_geography_settlements,
                                   index: { name: 'bt_hazard_coverage_by_settlement' }
      t.jsonb :area_codes, null: false, default: []

      t.index %i[source_id settlement_id], unique: true, name: 'bt_hazard_coverage_unique'
    end
  end
end
