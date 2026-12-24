# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::ContentMonitoring do
  let(:platform) { configure_host_platform }
  let(:author) { create(:better_together_person) }

  before { Current.platform = platform }
  after { Current.platform = nil }

  def rule(value, **attributes)
    create(:better_together_monitoring_rule, platform:, value:, **attributes)
  end

  def reply(content, **attributes)
    create(:comment, creator: author, platform:, content:, **attributes)
  end

  def flags_for(record)
    BetterTogether::Report.source_monitoring.where(reportable: record)
  end

  describe 'AC-S3 a match creates one case' do
    before { rule('cheap pills', kind: 'phrase', category: 'spam_or_scam') }

    it 'opens a case naming the rule and nobody, without copying the words', :aggregate_failures do
      comment = reply('Get CHEAP   Pills today')

      report = flags_for(comment).sole
      expect(report).to have_attributes(reporter: nil, category: 'spam_or_scam', harm_level: 'low', platform:)
      expect(report.reason).to include('cheap pills')
      expect([report.reason, report.private_details, report.safety_case.evidence].join).not_to include('today')
      expect(report.safety_case).to be_status_submitted
    end

    it 'keeps to one case, reopened only by a new match', :aggregate_failures do
      comment = reply('cheap pills')
      flags_for(comment).sole.safety_case.update!(status: 'closed_no_action')

      comment.update!(content: 'cheap pills, really')
      expect(flags_for(comment).sole.safety_case).to be_status_closed_no_action

      rule('gardens')
      comment.update!(content: 'cheap pills, gardens')

      expect(flags_for(comment).count).to eq(1)
      expect(flags_for(comment).sole.safety_case).to be_status_submitted
    end

    it 'leaves a closed case alone when nothing was rewritten' do
      comment = reply('cheap pills')
      flags_for(comment).sole.safety_case.update!(status: 'closed_no_action')

      comment.touch
      comment.save!

      expect(flags_for(comment).sole.safety_case).to be_status_closed_no_action
    end

    it 'matches whole words only' do
      expect(flags_for(reply('cheapskate pillsbury'))).to be_empty
    end
  end

  it 'reads formatted replies, link addresses and every language', :aggregate_failures do
    rule('bad.example', kind: 'link_domain')
    rule('arnaque')
    formatted = reply('', rich_content: '<a href="https://shop.bad.example/x">here</a>')
    translated = create(:better_together_post, platform:, title: 'Hello')
    Mobility.with_locale(:fr) { translated.update!(title: 'Une arnaque') }

    expect(flags_for(formatted).count).to eq(1)
    expect(flags_for(translated).count).to eq(1)
  end

  it 'checks direct messages' do
    rule('arnaque')

    expect(flags_for(create(:better_together_message, content: 'arnaque')).count).to eq(1)
  end

  it 'raises the harm level for a high-severity rule' do
    rule('threat', severity: 'high')

    expect(flags_for(reply('a threat')).sole.harm_level).to eq('high')
  end

  it 'moves the case up and tells reviewers when an edit adds something severe', :aggregate_failures do
    rule('lottery')
    rule('threat', severity: 'high', category: 'harassment')
    comment = reply('lottery')
    notifications = instance_double(BetterTogether::SafetyReportNotificationService, notify_submission: true)
    allow(BetterTogether::SafetyReportNotificationService).to receive(:new).and_return(notifications)

    comment.update!(content: 'lottery and a threat')

    expect(flags_for(comment).sole.safety_case).to have_attributes(category: 'harassment', harm_level: 'high')
    expect(notifications).to have_received(:notify_submission).once
  end

  it 'gives the case the platform whose rules raised it' do
    rule('gardens')
    comment = reply('gardens')
    Current.platform = create(:better_together_platform)
    comment.update!(content: 'gardens again')

    expect(flags_for(comment).sole.safety_case.platform).to eq(platform)
  end

  it 'finds a watched domain however the link is written' do
    rule('spam.example', kind: 'link_domain')
    rule('bücher.example', kind: 'link_domain')
    texts = ['http://spam.example/café', 'see http://spam.example!', 'go to www.spam.example.',
             'https://user@shop.spam.example:8080/x', 'https://xn--bcher-kva.example/a']

    expect(texts.map { |text| flags_for(reply(text)).count }).to all(eq(1))
  end

  describe 'spam signals (AC-S6)' do
    before { rule('unrelated') }

    it 'queues repeated text and leaves it visible', :aggregate_failures do
      comment = reply('buy ' * 30)

      expect(flags_for(comment).sole.harm_level).to eq('low')
      expect(comment.reload).not_to be_hidden
    end

    it 'queues a very high posting rate once' do
      comments = Array.new(18) { |i| reply("note #{i}") }

      expect(comments.map { |comment| flags_for(comment).count }.sum).to eq(1)
    end

    it 'does not count chat against its writer' do
      sender = create(:better_together_person)
      messages = Array.new(18) { |i| create(:better_together_message, sender:, content: "note #{i}") }

      expect(messages.map { |message| flags_for(message).count }.sum).to eq(0)
    end
  end

  it 'checks nothing on a platform with no active rule' do
    rule('spam', active: false)

    expect(flags_for(reply('spam ' * 30))).to be_empty
  end

  it 'never applies one platform’s rules to another' do
    create(:better_together_monitoring_rule, platform: create(:better_together_platform), value: 'gardens')

    expect(flags_for(reply('gardens'))).to be_empty
  end

  it 'saves the words even when checking fails', :aggregate_failures do
    rule('gardens')
    allow(BetterTogether::ContentMonitoring::Check).to receive(:new).and_raise(StandardError, 'broken')

    expect(reply('gardens')).to be_persisted
  end

  it 'is not applied to writes nobody is making now' do
    rule('gardens')

    comment = nil
    described_class.skip { comment = reply('gardens') } # rubocop:disable RSpec/SkipBlockInsideExample

    expect(flags_for(comment)).to be_empty
  end
end
