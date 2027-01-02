# frozen_string_literal: true

require 'rails_helper'

# Who may edit, hide, lock and pin (AC-F14 to AC-F17), and what a safety case keeps (AC-S2).
RSpec.describe 'Reply and topic moderation' do # rubocop:disable RSpec/DescribeClass
  let(:platform) { configure_host_platform }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:author) { member }
  let(:reader) { member }
  let(:moderator) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:post_record) do
    create(:better_together_post, platform:, community:, privacy: 'public', published_at: 1.day.ago,
                                  creator: create(:better_together_person))
  end
  let(:reply) { create(:comment, commentable: post_record, creator: author.person, platform:, content: 'First words') }

  before { Current.platform = platform }

  after { Current.platform = nil }

  def member
    user = create(:better_together_user, :confirmed)
    create(:better_together_person_community_membership, joinable: community, member: user.person, status: 'active')
    grant_content_publishing_agreement(user.person)
    user
  end

  def allows?(user, action, record = reply)
    Pundit.policy!(user, record).public_send("#{action}?")
  end

  def listed(user)
    Pundit.policy_scope!(user, post_record.comments).to_a
  end

  it 'lets only the author edit, and not once locked, hidden or removed', :aggregate_failures do
    expect(allows?(author, :update)).to be(true)
    expect(allows?(reader, :update)).to be(false)
    expect(allows?(moderator, :update)).to be(false)

    post_record.update!(locked_at: Time.current)
    expect(allows?(author, :update)).to be(false)
  end

  it 'refuses an edit from someone who could no longer post the reply', :aggregate_failures do
    expect(allows?(author, :update)).to be(true)

    post_record.create_comment_config!(permission: 'disabled')
    expect(allows?(author, :update)).to be(false)

    post_record.comment_config.update!(permission: 'community')
    BetterTogether::PersonBlock.create!(blocker: post_record.creator, blocked: author.person)
    expect(Pundit.policy!(author, reply.reload).update?).to be(false)
  end

  it 'tells open threads to drop words that are edited, hidden or removed' do
    reply

    expect { reply.update!(content: 'Changed') && reply.hide!(moderator.person) && reply.remove! }
      .to have_enqueued_job(Turbo::Streams::ActionBroadcastJob).at_least(3).times
  end

  it 'marks an edited reply' do
    expect { reply.update!(content: 'Second words') }.to change(reply, :edited_at).from(nil)
  end

  it 'keeps a hidden reply to its author and moderators', :aggregate_failures do
    reply.hide!(moderator.person)

    expect(listed(reader)).to be_empty
    expect(listed(nil)).to be_empty
    expect(listed(author)).to eq([reply])
    expect(listed(moderator)).to eq([reply])
    expect(allows?(reader, :show)).to be(false)
    expect(allows?(author, :update)).to be(false)
  end

  it 'keeps hidden words out of notices and mail' do
    reply.hide!(moderator.person)

    expect(reply.shareable_content).to eq(I18n.t('better_together.comments.hidden'))
  end

  it 'lets only moderators hide', :aggregate_failures do
    expect(allows?(moderator, :hide)).to be(true)
    expect(allows?(author, :hide)).to be(false)
    expect(allows?(reader, :hide)).to be(false)
  end

  it 'leaves hidden and removed replies out of topic figures' do
    reply.hide!(moderator.person)
    create(:comment, commentable: post_record, creator: reader.person, platform:).remove!

    summary = BetterTogether::TopicListing.new(user: moderator, platform:).summaries([post_record])

    expect(summary.fetch(post_record.id).replies).to eq(0)
  end

  it 'stops new replies on a locked topic, and keeps the lock from its author', :aggregate_failures do
    post_record.update!(locked_at: Time.current)

    expect(allows?(reader, :create, BetterTogether::Comment.new(commentable: post_record))).to be(false)
    post_author = create(:better_together_user, :confirmed)
    post_record.update!(creator: post_author.person)
    expect(allows?(post_author, :unlock, post_record)).to be(false)
    expect(allows?(moderator, :unlock, post_record)).to be(true)
  end

  describe 'evidence' do
    let!(:report) do
      create(:report, reportable: reply, reporter: reader.person, platform:, category: 'harassment',
                      harm_level: 'low', requested_outcome: 'content_review', reason: 'Unkind')
    end

    it 'keeps the words a reporter saw through an edit and a removal', :aggregate_failures do
      reply.update!(content: 'Second words')
      reply.remove!

      expect(report.safety_case.reload.evidence.pluck('text')).to eq(['First words', 'Second words'])
    end

    it 'adds no blank entry when an already removed reply is destroyed' do
      reply.remove!
      reply.destroy!

      expect(report.safety_case.reload.evidence.pluck('text')).to eq(['First words'])
    end

    it 'records nothing when the words do not change' do
      reply.hide!(moderator.person)

      expect(report.safety_case.reload.evidence).to be_empty
    end
  end
end
