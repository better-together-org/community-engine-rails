# frozen_string_literal: true

# The page that tells an event's story; its card opens that page instead of the event record.
class AddMainPageToBetterTogetherEvents < ActiveRecord::Migration[7.2]
  def change
    return if column_exists?(:better_together_events, :main_page_id)

    add_reference :better_together_events, :main_page, type: :uuid, index: { name: 'bt_events_by_main_page' },
                                                       foreign_key: { to_table: :better_together_pages, on_delete: :nullify }
  end
end
