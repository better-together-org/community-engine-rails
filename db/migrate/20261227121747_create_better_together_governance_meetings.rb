# frozen_string_literal: true

# A meeting of a governing body: the event it was, the notice given, attendance against quorum, and its agenda and
# minutes. Only a head count is kept, never who attended.
class CreateBetterTogetherGovernanceMeetings < ActiveRecord::Migration[7.2]
  def up
    return if table_exists?(:better_together_governance_meetings)

    create_bt_table :governance_meetings do |t|
      t.references :body, type: :uuid, null: false, index: { name: 'index_bt_governance_meetings_on_body' },
                          foreign_key: { to_table: :better_together_communities, on_delete: :cascade }
      # The record outlives its event and pages: the date is copied from the event.
      t.references :event, type: :uuid, index: { name: 'index_bt_governance_meetings_on_event' },
                           foreign_key: { to_table: :better_together_events, on_delete: :nullify }
      t.references :agenda_page, type: :uuid, index: { name: 'index_bt_governance_meetings_on_agenda_page' },
                                 foreign_key: { to_table: :better_together_pages, on_delete: :nullify }
      t.references :minutes_page, type: :uuid, index: { name: 'index_bt_governance_meetings_on_minutes_page' },
                                  foreign_key: { to_table: :better_together_pages, on_delete: :nullify }
      t.string :kind, null: false
      t.date :held_on, null: false
      t.date :notice_sent_on
      t.integer :attendance_count
      t.integer :quorum_required
      t.bt_references :platform, null: false, index: { name: 'index_bt_governance_meetings_on_platform_id' }
      t.index %i[body_id kind held_on], unique: true, name: 'index_bt_governance_meetings_on_body_kind_date'
      t.index %i[body_id event_id], unique: true, name: 'index_bt_governance_meetings_on_body_event'
    end
  end

  def down
    drop_table :better_together_governance_meetings, if_exists: true
  end
end
