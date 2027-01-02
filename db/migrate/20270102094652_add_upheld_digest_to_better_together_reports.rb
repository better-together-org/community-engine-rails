# frozen_string_literal: true

# The words a reviewer upheld, kept apart from reviewed_digest so a release is never read as an uphold.
class AddUpheldDigestToBetterTogetherReports < ActiveRecord::Migration[7.2]
  def change
    return if column_exists?(:better_together_reports, :upheld_digest)

    add_column :better_together_reports, :upheld_digest, :string
  end
end
