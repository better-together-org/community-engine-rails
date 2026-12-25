# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::SupportMessage, :support_platforms do
  it 'sits on the platform of its request, with an encrypted body' do
    request = create(:better_together_support_request, platform: tenant, requester: member.person)
    message = create(:better_together_support_message, support_request: request)
    row = described_class.connection.select_one(described_class.where(id: message.id).to_sql)

    expect(message.platform_id).to eq(tenant.id)
    expect(row['body']).not_to include('half way')
  end
end
