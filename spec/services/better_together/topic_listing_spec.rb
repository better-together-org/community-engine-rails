# frozen_string_literal: true

require 'rails_helper'

# Counts and order must follow what CommentPolicy lets each viewer read (AC-F2, AC-F4).
RSpec.describe BetterTogether::TopicListing do
  let(:platform) { configure_host_platform }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:member) { viewer(member: true) }
  let(:outsider) { viewer(member: false) }
  let(:blocker) { viewer(member: true) }
  let(:blocked_commenter) { create(:better_together_person, platform:) }
  let!(:open_post) { topic('Open', published_at: 3.days.ago) }
  let!(:members_only) { topic('Members only replies', published_at: 2.days.ago) }
  let!(:quiet) { topic('Quiet', published_at: 1.day.ago) }

  before do
    Current.platform = platform
    create(:comment_config, commentable: members_only, visibility: 'community')
    reply(open_post, 2.hours.ago)
    reply(open_post, 1.hour.ago, creator: blocked_commenter)
    reply(members_only, 1.minute.ago)
    BetterTogether::PersonBlock.create!(blocker: blocker.person, blocked: blocked_commenter)
  end

  after { Current.platform = nil }

  def viewer(member:)
    user = create(:better_together_user, :confirmed)
    if member
      create(:better_together_person_community_membership, joinable: community, member: user.person, status: 'active')
    end
    user
  end

  def topic(title, **attributes)
    create(:better_together_post, title:, platform:, community:, privacy: 'public', **attributes)
  end

  def reply(post, at, creator: create(:better_together_person, platform:))
    create(:comment, commentable: post, creator:, platform:, created_at: at)
  end

  def listing(user)
    described_class.new(user:, platform:)
  end

  def posts
    BetterTogether::Post.where(id: [open_post.id, members_only.id, quiet.id])
  end

  def counts(user)
    listing(user).summaries(posts.to_a).transform_values(&:replies)
  end

  def policy_counts(user)
    posts.to_h do |post|
      [post.id, BetterTogether::CommentPolicy::Scope.new(user, post.comments).resolve.to_a.size]
    end
  end

  it 'counts exactly the replies the comment policy shows each viewer', :aggregate_failures do
    [member, outsider, blocker].each do |user|
      expect(counts(user)).to eq(policy_counts(user))
    end
  end

  it 'orders by the latest reply the viewer may read', :aggregate_failures do
    expect(listing(member).order(posts).map(&:title)).to eq(['Members only replies', 'Open', 'Quiet'])
    expect(listing(outsider).order(posts).map(&:title)).to eq(['Open', 'Quiet', 'Members only replies'])
  end

  it 'puts pinned topics first' do
    quiet.update!(pinned_at: Time.current)

    expect(listing(member).order(posts).first).to eq(quiet)
  end

  it 'keeps pins to their community listing' do
    quiet.update!(pinned_at: Time.current)

    expect(listing(member).order(posts, pins_first: false).first.title).to eq('Members only replies')
  end

  it 'leaves out drafts and scheduled posts' do
    quiet.update!(published_at: 1.week.from_now)

    expect(listing(member).order(posts)).not_to include(quiet)
  end

  it 'never takes a time or a poster from a reply the viewer may not read', :aggregate_failures do
    summary = listing(outsider).summaries(posts.to_a).fetch(members_only.id)

    expect(summary.last_activity_at).to be_within(1.second).of(members_only.published_at)
    expect(summary.posters).to be_empty
  end
end
