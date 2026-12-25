# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::SupportMessagePolicy, :support_platforms do
  let(:request) { create(:better_together_support_request, platform: tenant, requester: member.person) }
  let(:note) { build(:better_together_support_message, support_request: request, kind: 'internal_note', author: tenant_staff.person) }
  let(:reply) { build(:better_together_support_message, support_request: request, author: member.person) }

  it 'lets the requester reply but not see or write internal notes' do
    on(tenant) do
      expect(described_class.new(member, reply).create?).to be(true)
      expect(described_class.new(member, note).create?).to be(false)
      expect(described_class.new(member, build(:better_together_support_message, support_request: request,
                                                                                 author: tenant_staff.person)).create?)
        .to be(false)
      expect(described_class.new(member, note).show?).to be(false)
    end
  end

  it 'lets staff write notes' do
    on(tenant) { expect(described_class.new(tenant_staff, note).create?).to be(true) }
  end

  it 'refuses replies to a closed request' do
    request.update!(status: 'closed')

    on(tenant) { expect(described_class.new(member, reply).create?).to be(false) }
  end
end
