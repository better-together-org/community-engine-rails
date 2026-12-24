# frozen_string_literal: true

# How an event's date is shown: with a time, as whole days, or as a year only (for past events whose date is not known).
class AddDatePrecisionToBetterTogetherEvents < ActiveRecord::Migration[7.2]
  def change
    return if column_exists?(:better_together_events, :date_precision)

    add_column :better_together_events, :date_precision, :string, limit: 10, default: 'time', null: false
  end
end
