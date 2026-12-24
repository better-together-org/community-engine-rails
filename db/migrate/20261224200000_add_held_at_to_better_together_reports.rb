# frozen_string_literal: true

# When an automated report holds what it flagged out of view until a reviewer decides.
class AddHeldAtToBetterTogetherReports < ActiveRecord::Migration[7.2]
  REPORTS = :better_together_reports
  INDEX = 'index_bt_reports_holding'

  def change
    add_column REPORTS, :held_at, :datetime unless column_exists?(REPORTS, :held_at)
    return if index_name_exists?(REPORTS, INDEX)

    add_index REPORTS, %i[reportable_type reportable_id], where: 'held_at IS NOT NULL', name: INDEX
  end
end
