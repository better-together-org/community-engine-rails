# frozen_string_literal: true

# What a community membership rests on when it is a seat or an office on a governing body: how it was conferred,
# why it ended and how precisely its dates are known. The dates themselves stay on the membership.
class CreateBetterTogetherGovernanceMandates < ActiveRecord::Migration[7.2]
  def up
    return if table_exists?(:better_together_governance_mandates)

    create_bt_table :governance_mandates do |t|
      t.references :membership, type: :uuid, null: false,
                                index: { unique: true, name: 'index_bt_governance_mandates_on_membership' },
                                # Cascades because account and community purges delete memberships without callbacks.
                                foreign_key: { to_table: :better_together_person_community_memberships,
                                               on_delete: :cascade }
      t.references :seat, type: :uuid, polymorphic: true,
                          index: { name: 'index_bt_governance_mandates_on_seat' }
      t.references :conferred_by, type: :uuid, polymorphic: true,
                                  index: { name: 'index_bt_governance_mandates_on_conferred_by' }
      t.string :kind, null: false
      t.string :title
      t.string :end_reason
      t.string :start_precision, null: false, default: 'day'
      t.string :end_precision, null: false, default: 'day'
      t.boolean :listed, null: false, default: false
      t.bt_references :platform, index: { name: 'index_bt_governance_mandates_on_platform_id' }
    end
  end

  def down
    drop_table :better_together_governance_mandates, if_exists: true
  end
end
