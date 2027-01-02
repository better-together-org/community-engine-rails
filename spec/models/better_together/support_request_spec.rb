# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::SupportRequest, :support_platforms do
  it 'sends a member request to their own platform' do
    request = create(:better_together_support_request, platform: tenant, requester: member.person)

    expect(request.recipient_platform).to eq(tenant)
    expect(request).not_to be_sent_to_operator
  end

  it 'sends a request from hosted support staff to the operator (SUP-H1)' do
    request = create(:better_together_support_request, platform: tenant, requester: tenant_staff.person)

    expect(request.recipient_platform).to eq(host)
    expect(request).to be_sent_to_operator
  end

  it 'stores subject, guest name and guest address encrypted' do
    request = create(:better_together_support_request, :unconfirmed)
    row = described_class.connection.select_one(
      described_class.where(id: request.id).to_sql
    )

    expect(row.values_at('subject', 'guest_name', 'guest_email').join).not_to match(/upload|Visitor|example\.test/)
    expect(described_class.find_by(guest_email: 'Sam.Visitor@example.test')).to eq(request)
  end

  it 'needs a requester or a guest address only when created' do
    expect(build(:better_together_support_request, requester: nil)).not_to be_valid

    request = create(:better_together_support_request)
    request.update!(requester: nil)

    expect(request).to be_valid
  end

  it 'refuses unknown categories and statuses' do
    request = build(:better_together_support_request, category: 'safety', status: 'lost')
    request.validate

    expect(request.errors.attribute_names).to include(:category, :status)
  end
end
