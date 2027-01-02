# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Support::RecipientResolver, :support_platforms do
  def manage(operator, managed, scopes: %w[support])
    create(:better_together_platform_association, :active, operator_platform: operator, managed_platform: managed,
                                                           granted_scopes: scopes)
  end

  it 'falls back to the local host platform when no association grants support' do
    expect(described_class.operator_for(tenant)).to eq(host)
  end

  it 'has no operator for the host platform itself' do
    expect(described_class.operator_for(host)).to be_nil
    expect(described_class.recipient_for(host, host_staff.person)).to eq(host)
  end

  it 'prefers an active association that grants support' do
    operator = create(:better_together_platform, type: 'BetterTogether::OperatorPlatform', host: false)
    manage(operator, tenant)

    expect(described_class.operator_for(tenant)).to eq(operator)
  end

  it 'ignores an association without the support scope' do
    operator = create(:better_together_platform, type: 'BetterTogether::OperatorPlatform', host: false)
    manage(operator, tenant, scopes: %w[billing])

    expect(described_class.operator_for(tenant)).to eq(host)
  end

  it 'keeps members and guests on their own platform' do
    expect(described_class.recipient_for(tenant, member.person)).to eq(tenant)
    expect(described_class.recipient_for(tenant, nil)).to eq(tenant)
  end
end
