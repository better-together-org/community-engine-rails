# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::FollowAudience, :notices do
  let(:platform) { BetterTogether::Platform.find_by!(host: true) }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:author) { notice_member(platform).person }
  let(:record) do
    create(:better_together_post, platform:, community:, creator: author, privacy: 'community', published_at: 1.day.ago)
  end

  around { |example| Current.set(platform:) { example.run } }

  def follower(in_community: true)
    user = notice_member(platform)
    notice_community_member(community, user) if in_community
    BetterTogether::Follow.watch!(user.person, record)
    user.person
  end

  def audience
    described_class.new(record, follows: BetterTogether::Follow.of(record), actor: author).people
  end

  def query_count
    count = 0
    counter = ->(*, payload) { count += 1 unless %w[SCHEMA TRANSACTION].include?(payload[:name]) || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, 'sql.active_record') { audience }
    count
  end

  it 'includes only followers who may read the post and are not blocked either way' do
    member = follower
    follower(in_community: false)
    create(:person_block, blocker: author, blocked: follower)
    create(:person_block, blocker: follower, blocked: author)

    expect(audience).to contain_exactly(member)
  end

  it 'does not query more for more followers' do
    2.times { follower }
    few = query_count
    4.times { follower }

    expect(query_count).to be <= few
  end
end
