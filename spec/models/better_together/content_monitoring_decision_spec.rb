# frozen_string_literal: true

require 'rails_helper'

# A reviewer's decision is about the words they saw, and releasing sends what the hold kept back.
RSpec.describe BetterTogether::ContentMonitoring do
  let(:platform) { configure_host_platform }
  let(:author) { create(:better_together_person) }
  let(:reviewer) { create(:better_together_person) }

  before do
    Current.platform = platform
    create(:better_together_monitoring_rule, platform:, value: 'gardens', severity: 'high')
  end

  after { Current.platform = nil }

  def report_for(record)
    BetterTogether::Report.source_monitoring.find_by!(reportable: record)
  end

  def release(record)
    described_class::Review.new(report_for(record).safety_case, reviewer).release
  end

  it 'holds released words again once they are rewritten', :aggregate_failures do
    comment = create(:comment, creator: author, platform:, content: 'gardens are lovely')
    release(comment)
    expect(comment.reload).not_to be_held

    comment.update!(content: 'gardens, rewritten')

    expect(report_for(comment).held_at).to be_present
    expect(report_for(comment).safety_case).to be_status_submitted
  end

  it 'never releases an upheld case, whatever the case status says', :aggregate_failures do
    comment = create(:comment, creator: author, platform:, content: 'gardens are lovely')
    described_class::Review.new(report_for(comment).safety_case, reviewer).uphold
    report_for(comment).safety_case.update!(status: 'triaged')

    expect(release(comment)).to be(false)
    expect(comment.reload).to be_held
  end

  it 'keeps a visible upheld item upheld when the case status changes', :aggregate_failures do
    create(:better_together_monitoring_rule, platform:, value: 'meadows', severity: 'low')
    comment = create(:comment, creator: author, platform:, content: 'meadows are lovely')
    report = report_for(comment)
    described_class::Review.new(report.safety_case, reviewer).uphold
    report.safety_case.update!(status: 'triaged')

    expect(report.reload.held_at).to be_nil
    expect(report).to be_upheld
    expect(release(comment)).to be(false)
  end

  it 'does not treat released words as upheld when they come back', :aggregate_failures do
    comment = create(:comment, creator: author, platform:, content: 'gardens are lovely')
    release(comment)
    comment.update!(content: 'gardens, rewritten')
    comment.update!(content: 'gardens are lovely')

    expect(report_for(comment).held_at).to be_present
    expect(report_for(comment)).not_to be_upheld
    expect(release(comment)).to be(true)
  end

  it 'links the held notice for an occurrence comment to its event' do
    writer = create(:better_together_user, :confirmed)
    event = create(:better_together_event, :upcoming, platform:, privacy: 'public')
    recurrence = create(:recurrence, :weekly, schedulable: event)
    date = recurrence.occurrences_between(Time.current, 1.year.from_now).first.to_date
    occurrence = event.event_occurrences.create!(occurrence_date: date)
    comment = create(:comment, commentable: occurrence, creator: writer.person, platform:, content: 'gardens')
    notifier = BetterTogether::ContentHeldNotifier.with(record: report_for(comment))

    expect(notifier.url_for(writer.person)).to end_with("/events/#{event.slug}")
  end

  it 'links the held notice to the item only for someone who may open it', :aggregate_failures do
    writer = create(:better_together_user, :confirmed)
    post = create(:better_together_post, creator: writer.person, author: writer.person, platform:, title: 'gardens')
    notifier = BetterTogether::ContentHeldNotifier.with(record: report_for(post))
    other = create(:better_together_user, :confirmed)

    expect(notifier.url_for(writer.person)).to end_with("/posts/#{post.slug}")
    expect(notifier.url_for(other.person)).to be_nil
  end

  it 'sends the message notice when a held message is released' do
    conversation = create(:better_together_conversation, creator: author)
    message = create(:better_together_message, conversation:, sender: author, content: 'gardens')
    notices = -> { Noticed::Event.where(type: 'BetterTogether::NewMessageNotifier', record: message).count }

    expect { release(message) }.to change(&notices).from(0).to(1)
  end

  it 'lets nobody decide the case about their own profile', :aggregate_failures do
    manager = create(:better_together_user, :confirmed, :platform_manager)
    manager.person.update!(description: 'gardens')
    safety_case = report_for(manager.person).safety_case

    expect(BetterTogether::Safety::CasePolicy.new(manager, safety_case).update?).to be(true)
    expect(BetterTogether::Safety::CasePolicy.new(manager, safety_case).decide?).to be(false)
  end
end
