# frozen_string_literal: true

# The name and boundary a region or settlement had over a date range. Guarded: a host that renamed its own table to
# this name before this migration runs keeps it and its rows. For the same reason a rollback drops nothing.
class CreateBetterTogetherGeographyPlaceVersions < ActiveRecord::Migration[7.2]
  def change
    create_place_versions unless table_exists?(:better_together_geography_place_versions)
  end

  private

  def create_place_versions # rubocop:disable Metrics/MethodLength
    create_bt_table :geography_place_versions do |t|
      t.references :place, type: :uuid, polymorphic: true, null: false, index: false
      t.string :name, null: false
      t.date :valid_from, null: false
      t.date :valid_to
      t.geography :boundary, limit: { srid: 4326, type: 'multi_polygon', geographic: true }
      t.decimal :area_km2, precision: 12, scale: 2
      t.string :authority, null: false
      t.string :source_url
      t.string :source_sha256, limit: 64
      t.string :license
      t.index %i[place_type place_id valid_from], unique: true, name: 'by_geography_place_version_start'
      t.index :boundary, using: :gist, name: 'by_geography_place_version_boundary'
    end
  end
end
