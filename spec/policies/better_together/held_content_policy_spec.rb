# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::HeldContentPolicy do
  let(:platform) { configure_host_platform }
  let(:writer_user) { create(:better_together_user, :confirmed) }
  let(:writer) { writer_user.person }
  let(:member) { create(:better_together_user, :confirmed) }
  let(:manager) { create(:better_together_user, :confirmed, :platform_manager) }

  before do
    Current.platform = platform
    create(:better_together_monitoring_rule, platform:, value: 'threat', severity: 'high')
    create(:better_together_monitoring_rule, platform:, value: 'lottery')
  end

  after { Current.platform = nil }

  def post_saying(words)
    create(:better_together_post, :published, :public, platform:, creator: writer, author: writer, title: words)
  end

  def listed(user, model)
    Pundit.policy_scope!(user, model).map(&:id)
  end

  def held_report(record)
    BetterTogether::Report.holding.find_by(reportable: record)
  end

  it 'AC-S5 holds a severe match from everyone but its writer', :aggregate_failures do
    post = post_saying('a threat')

    expect(post).to be_held
    [nil, member, manager].each do |viewer|
      expect(Pundit.policy(viewer, post).show?).to be(false)
      expect(listed(viewer, BetterTogether::Post)).not_to include(post.id)
    end
    expect(Pundit.policy(writer_user, post).show?).to be(true)
    expect(listed(writer_user, BetterTogether::Post)).to include(post.id)
  end

  it 'AC-S6 leaves a low-severity match visible', :aggregate_failures do
    post = post_saying('lottery')

    expect(post).not_to be_held
    expect(Pundit.policy(member, post).show?).to be(true)
  end

  it 'holds a reply from moderators too, and keeps its words out of notices', :aggregate_failures do
    post = post_saying('Gardens')
    comment = create(:comment, commentable: post, platform:, creator: writer, content: 'a threat')

    expect(listed(manager, BetterTogether::Comment)).not_to include(comment.id)
    expect(Pundit.policy(manager, comment).show?).to be(false)
    expect(listed(writer_user, BetterTogether::Comment)).to include(comment.id)
    expect(comment.shareable_content).not_to include('threat')
    expect { BetterTogether::CommentAddedNotifier.with(record: comment, comment:).deliver_later(member.person) }
      .not_to change(Noticed::Notification, :count)
  end

  it 'tells the writer, once', :aggregate_failures do
    post = nil
    expect { post = post_saying('a threat') }.to change { writer.notifications.count }.by(1)

    expect { post.update!(title: 'still a threat') }.not_to(change { writer.notifications.count })
    expect(post).to be_held
  end

  it 'stays held when the writer edits the words away' do
    post = post_saying('a threat')
    post.update!(title: 'nothing to see')

    expect(post).to be_held
  end

  it 'keeps a held message from the rest of the conversation', :aggregate_failures do
    message = create(:better_together_message, sender: writer, content: 'a threat')

    expect(message.conversation.messages.readable_by(member.person)).not_to include(message)
    expect(message.conversation.messages.readable_by(writer)).to include(message)
  end

  it 'queues a profile without hiding the person', :aggregate_failures do
    writer.update!(description: 'a threat')

    expect(BetterTogether::Report.source_monitoring.where(reportable: writer)).to exist
    expect(BetterTogether::Report.holding).to be_empty
  end

  it 'keeps the words saved when the check fails in the database' do
    allow(BetterTogether::ContentMonitoring::Check).to receive(:new) do
      BetterTogether::MonitoringRule.connection.execute('SELECT * FROM no_such_table')
    end

    expect(post_saying('anything').reload).to be_persisted
  end

  it 'counts no held reply in the topics view' do
    post = post_saying('Gardens')
    create(:comment, commentable: post, platform:, creator: writer, content: 'a threat')

    summary = BetterTogether::TopicListing.new(platform:, user: member).summaries([post])

    expect(summary.fetch(post.id).replies).to eq(0)
  end

  it 'releases and upholds, noting who decided', :aggregate_failures do
    released = post_saying('a threat')
    upheld = post_saying('another threat')
    reviewer = manager.person

    BetterTogether::ContentMonitoring::Review.new(held_report(released).safety_case, reviewer).release
    upheld_case = held_report(upheld).safety_case
    BetterTogether::ContentMonitoring::Review.new(upheld_case, reviewer).uphold

    expect(Pundit.policy(member, released.reload).show?).to be(true)
    expect(Pundit.policy(member, upheld.reload).show?).to be(false)
    expect(upheld_case.reload).to be_status_resolved
    expect(upheld_case.notes.map(&:author)).to eq([reviewer])
  end

  it 'keeps a role that may edit from opening a held record to edit', :aggregate_failures do
    post = post_saying('a threat')

    expect(Pundit.policy(manager, post).edit?).to be(false)
    expect(Pundit.policy(manager, post).update?).to be(false)
    expect(Pundit.policy(writer_user, post).update?).to be(true)
  end

  it 'holds a membership request from the managers who would list it', :aggregate_failures do
    request = create('better_together/joatu/membership_request', creator: writer, description: 'a threat')

    expect(request).to be_held
    expect(Pundit.policy(manager, request).show?).to be(false)
    expect(BetterTogether::Joatu::MembershipRequestPolicy::Scope.new(manager, BetterTogether::Joatu::Request).resolve)
      .not_to include(request)
  end

  it 'leaves the decision about a held record to a reviewer who did not write it', :aggregate_failures do
    post = create(:better_together_post, :published, :public, platform:, creator: manager.person,
                                                              author: manager.person, title: 'a threat')
    safety_case = held_report(post).safety_case

    expect(Pundit.policy(manager, safety_case).update?).to be(true)
    expect(Pundit.policy(manager, safety_case).decide?).to be(false)
  end

  it 'does not hide what is already on view when an unrelated change saves it', :aggregate_failures do
    post = post_saying('open day')
    create(:better_together_monitoring_rule, platform:, value: 'open day', severity: 'high')

    BetterTogether::Post.find(post.id).update!(pinned_at: Time.current)

    expect(post).not_to be_held
  end
end
