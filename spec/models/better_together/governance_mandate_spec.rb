# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::GovernanceMandate do
  subject(:mandate) { create(:better_together_governance_mandate) }

  it 'belongs to the platform of its membership and is unlisted unless said otherwise' do
    expect(mandate).to have_attributes(platform_id: mandate.membership.platform_id, listed: false,
                                       start_precision: 'day')
  end

  it 'rejects an unknown kind, end reason or date precision' do
    mandate.assign_attributes(kind: 'bought', end_reason: 'bored', start_precision: 'week')

    expect(mandate).not_to be_valid
    expect(mandate.errors.attribute_names).to include(:kind, :end_reason, :start_precision)
  end

  it 'allows one mandate per membership' do
    second = build(:better_together_governance_mandate, membership: mandate.membership)

    expect(second).not_to be_valid
  end

  it 'goes with its membership' do
    mandate.membership.destroy!

    expect(described_class.where(id: mandate.id)).to be_empty
  end
end
