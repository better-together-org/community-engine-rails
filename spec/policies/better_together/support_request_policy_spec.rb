# frozen_string_literal: true

require 'rails_helper'

# Visibility across a hosted platform and its operator (SUP-M3, SUP-O1, SUP-X3).
RSpec.describe BetterTogether::SupportRequestPolicy, :support_platforms do
  let!(:member_request) { create(:better_together_support_request, platform: tenant, requester: member.person) }
  let!(:to_operator) { create(:better_together_support_request, platform: tenant, requester: tenant_staff.person) }
  let!(:unconfirmed) { create(:better_together_support_request, :unconfirmed, platform: tenant) }
  let!(:note) do
    create(:better_together_support_message, support_request: to_operator, author: host_staff.person,
                                             kind: 'internal_note')
  end

  def requests_for(user, platform)
    on(platform) { described_class::Scope.new(user, BetterTogether::SupportRequest).resolve.to_a }
  end

  def notes_for(user, platform)
    on(platform) { BetterTogether::SupportMessagePolicy::Scope.new(user, BetterTogether::SupportMessage).resolve.to_a }
  end

  it 'shows a member only their own request' do
    expect(requests_for(member, tenant)).to contain_exactly(member_request)
    expect(requests_for(member, host)).to be_empty
  end

  it 'shows hosted support staff their platform, without unconfirmed requests' do
    expect(requests_for(tenant_staff, tenant)).to contain_exactly(member_request, to_operator)
    expect(requests_for(tenant_staff, tenant)).not_to include(unconfirmed)
  end

  it 'shows the operator only what was addressed to it' do
    expect(requests_for(host_staff, host)).to contain_exactly(to_operator)
  end

  it 'keeps operator notes from the hosted platform' do
    expect(notes_for(host_staff, host)).to contain_exactly(note)
    expect(notes_for(tenant_staff, tenant)).to be_empty
    on(tenant) do
      expect(BetterTogether::SupportMessagePolicy.new(tenant_staff, note).show?).to be(false)
    end
  end

  it 'gives nothing to a platform manager role elsewhere or to nobody' do
    expect(requests_for(support_staff_of(tenant), host)).to be_empty
    expect(requests_for(nil, tenant)).to be_empty
  end

  it 'lets only hosted staff escalate a request addressed to them' do
    on(tenant) do
      expect(described_class.new(tenant_staff, member_request).escalate?).to be(true)
      expect(described_class.new(tenant_staff, to_operator).escalate?).to be(false)
      expect(described_class.new(member, member_request).escalate?).to be(false)
    end
  end

  it 'never allows deletion' do
    on(tenant) { expect(described_class.new(tenant_staff, member_request).destroy?).to be(false) }
  end

  describe 'escalation and accounts without a person' do
    let(:request) { create(:better_together_support_request, platform: tenant, requester: member.person) }

    it 'does not escalate a closed request or one already escalated' do
      closed = create(:better_together_support_request, platform: tenant, requester: member.person, status: 'closed')
      create(:better_together_support_request, platform: tenant, requester: tenant_staff.person, parent: request)

      on(tenant) do
        expect(described_class.new(tenant_staff, closed).escalate?).to be(false)
        expect(described_class.new(tenant_staff, request).escalate?).to be(false)
      end
    end

    it 'lists nothing for an account without a person' do
      on(tenant) do
        user = instance_double(BetterTogether::User, person: nil)

        expect(described_class::Scope.new(user, BetterTogether::SupportRequest).resolve).to be_empty
      end
    end
  end

  it 'refuses a new request in another name or with staff decisions already made' do
    build_request = ->(**attrs) { BetterTogether::SupportRequest.new(platform: tenant, **attrs) }

    on(tenant) do
      expect(described_class.new(member, build_request.call(requester: member.person)).create?).to be(true)
      expect(described_class.new(member, build_request.call(requester: tenant_staff.person)).create?).to be(false)
      expect(described_class.new(member, build_request.call(assignee: tenant_staff.person)).create?).to be(false)
      expect(described_class.new(member, build_request.call(status: 'resolved')).create?).to be(false)
    end
  end

  it 'blocks deleting a platform that others have asked for help' do
    operator = create(:better_together_platform, host: false)
    create(:better_together_support_request, platform: tenant, requester: member.person)
      .update!(recipient_platform: operator)

    expect(operator.destroy).to be_falsey
    expect(operator.errors.full_messages.join).to match(/support/i)
  end

  it 'makes a guest request wait for email confirmation' do
    guest = ->(status) { BetterTogether::SupportRequest.new(platform: tenant, guest_email: 'g@example.test', status:) }

    on(tenant) do
      expect(described_class.new(nil, guest.call('unconfirmed')).create?).to be(true)
      expect(described_class.new(nil, guest.call('open')).create?).to be(false)
    end
  end

  it 'refuses a request for another platform, or under nobody’s name from an account' do
    on(tenant) do
      elsewhere = BetterTogether::SupportRequest.new(platform: host, requester: member.person)
      nameless = BetterTogether::SupportRequest.new(platform: tenant, guest_email: 'g@example.test')

      expect(described_class.new(member, elsewhere).create?).to be(false)
      expect(described_class.new(member, nameless).create?).to be(false)
    end
  end
end
