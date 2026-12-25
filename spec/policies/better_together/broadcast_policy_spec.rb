# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::BroadcastPolicy, :notices do
  let(:platform) { configure_host_platform }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:other_community) { create(:better_together_community, platform:, privacy: 'private') }
  let(:manager) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:organizer) { notice_organizer(community) }
  let(:member) { notice_member(platform) }
  let(:sender) { create(:better_together_person) }
  let(:platform_draft) { create(:better_together_broadcast, platform:, sender:) }
  let(:community_draft) { create(:better_together_broadcast, platform:, community:, sender:) }
  let(:other_draft) { create(:better_together_broadcast, platform:, community: other_community, sender:) }

  before { Current.platform = platform }

  after { Current.platform = nil }

  def allows?(user, record, query)
    described_class.new(user, record).public_send(query)
  end

  def visible_to(user)
    described_class::Scope.new(user, BetterTogether::Broadcast).resolve.to_a
  end

  it 'lets platform managers send platform broadcasts and nobody else', :aggregate_failures do
    expect(allows?(manager, platform_draft, :deliver?)).to be(true)
    expect(allows?(organizer, platform_draft, :create?)).to be(false)
    expect(allows?(member, platform_draft, :create?)).to be(false)
    expect(allows?(nil, platform_draft, :show?)).to be(false)
  end

  it 'AC-N11 limits organizers to their own community', :aggregate_failures do
    expect(allows?(organizer, community_draft, :deliver?)).to be(true)
    expect(allows?(organizer, other_draft, :create?)).to be(false)
    expect(allows?(manager, other_draft, :show?)).to be(false)
    expect(allows?(member, community_draft, :create?)).to be(false)
  end

  it 'shows drafts to senders only', :aggregate_failures do
    platform_draft
    community_draft
    other_draft

    expect(visible_to(manager)).to contain_exactly(platform_draft)
    expect(visible_to(organizer)).to contain_exactly(community_draft)
    expect(visible_to(member)).to be_empty
    expect(visible_to(nil)).to be_empty
  end

  it 'shows a sent broadcast to its recipients and, for public communities, to platform managers',
     :aggregate_failures do
    platform.update!(privacy: 'public')
    perform_enqueued_jobs { community_draft.notifier.deliver([member.person]) }
    Current.platform = platform # running jobs resets the request context
    community_draft.update!(status: 'sent')
    other_draft.update!(status: 'sent')

    expect(visible_to(member)).to contain_exactly(community_draft)
    expect(allows?(member, community_draft, :show?)).to be(true)
    expect(allows?(manager, community_draft, :show?)).to be(true)
    expect(allows?(manager, other_draft, :show?)).to be(false)
  end

  it 'AC-X3 refuses a broadcast of another platform' do
    other = create(:better_together_platform)
    record = create(:better_together_broadcast, platform: other, sender:)

    expect(allows?(manager, record, :show?)).to be(false)
  end

  it 'keeps sent community broadcasts from platform managers while the platform is private', :aggregate_failures do
    platform.update!(privacy: 'private')
    community_draft.update!(status: 'sent')

    expect(allows?(manager, community_draft, :show?)).to be(false)
    expect(visible_to(manager)).not_to include(community_draft)
  end
end
