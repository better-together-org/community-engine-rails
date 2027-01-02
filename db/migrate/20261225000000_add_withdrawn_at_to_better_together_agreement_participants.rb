# frozen_string_literal: true

# Consent can be withdrawn. The acceptance stays as evidence; the withdrawal is recorded beside it.
class AddWithdrawnAtToBetterTogetherAgreementParticipants < ActiveRecord::Migration[7.2]
  def change
    table = :better_together_agreement_participants
    add_column table, :withdrawn_at, :datetime unless column_exists?(table, :withdrawn_at)
  end
end
