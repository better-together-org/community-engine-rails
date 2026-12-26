# frozen_string_literal: true

# Editing or removing a reportable record looks its reports up by the record. The only composite index
# starts with the reporter, so that lookup scanned the table.
class AddReportableIndexToBetterTogetherReports < ActiveRecord::Migration[7.2]
  def change
    return unless table_exists?(:better_together_reports)

    add_index :better_together_reports, %i[reportable_type reportable_id],
              name: 'index_better_together_reports_on_reportable', if_not_exists: true
  end
end
