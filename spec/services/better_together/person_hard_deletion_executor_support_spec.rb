# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe BetterTogether::PersonHardDeletionExecutor, :support_platforms do
  let(:request) { create(:better_together_support_request, platform: tenant, requester: member.person) }

  # The purge removes the primary community only when the person created it, as in the executor spec.
  def purge(person)
    person.update!(community: create(:better_together_community, creator: person))
    described_class.call(person:, reviewed_by: nil, reason: 'spec')
  end

  it 'keeps other people’s requests when support staff are purged' do
    staff = tenant_staff.person
    request.update!(assignee: staff)
    reply = create(:better_together_support_message, support_request: request, author: staff)
    event = create(:better_together_support_event, support_request: request, actor: staff)

    purge(staff)

    expect(request.reload.assignee_id).to be_nil
    expect(reply.reload.author_id).to be_nil
    expect(event.reload.actor_id).to be_nil
  end

  it 'removes the purged person’s own requests' do
    event = create(:better_together_support_event, support_request: request, actor: member.person)

    purge(member.person)

    expect(BetterTogether::SupportRequest.exists?(request.id)).to be(false)
    expect(BetterTogether::SupportEvent.exists?(event.id)).to be(false)
  end
end
