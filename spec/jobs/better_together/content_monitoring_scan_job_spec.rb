# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::ContentMonitoringScanJob do
  include ActiveJob::TestHelper

  let(:platform) { configure_host_platform }
  let(:author) { create(:better_together_person) }
  let(:endpoint) { 'https://scanner.example.test/scan' }
  let(:provider) do
    BetterTogether::ContentMonitoring::WebhookProvider.new(name: 'stub', endpoint:, secret: 's' * 32,
                                                           hosting: :self_hosted)
  end

  before do
    Current.platform = platform
    BetterTogether::ContentMonitoring.register_provider(provider)
    platform.update!(content_monitoring_provider: 'stub')
  end

  after do
    BetterTogether.clear_adapters!(:content_monitoring)
    Current.platform = nil
  end

  def post_saying(words)
    create(:better_together_post, :published, :public, platform:, creator: author, author:, title: words)
  end

  def scan_of(record)
    BetterTogether::MonitoringScan.find_by!(scannable: record)
  end

  def report_of(record)
    BetterTogether::Report.source_monitoring.find_by(reportable: record)
  end

  def answer(**body)
    stub_request(:post, endpoint).to_return(status: 200, body: body.to_json)
  end

  it 'AC-S11 sends the words and an opaque reference, signed', :aggregate_failures do
    answer(verdict: 'clean')
    sent = nil
    WebMock.after_request { |request, _| sent = request }

    post = post_saying('Ordinary words')
    perform_enqueued_jobs(only: described_class)

    body = JSON.parse(sent.body)
    expect(body.keys).to contain_exactly('reference', 'text')
    expect(body['text']).to include('Ordinary words')
    expect(sent.body).not_to include(author.id, author.name)
    timestamp = sent.headers['X-Bt-Webhook-Timestamp']
    expect(sent.headers['X-Bt-Webhook-Signature']).to eq(provider.signature(sent.body, timestamp))
    expect(scan_of(post)).to be_status_clean
    expect(report_of(post)).to be_nil
  end

  it 'AC-S7 acts on a severe verdict as on a local one', :aggregate_failures do
    answer(verdict: 'flagged', category: 'harassment', severity: 'high')

    post = post_saying('Words the service dislikes')
    perform_enqueued_jobs(only: described_class)

    expect(post).to be_held
    expect(report_of(post)).to have_attributes(category: 'harassment', harm_level: 'high', reporter: nil)
    expect(report_of(post).reason).not_to include('dislikes')
  end

  it 'AC-S8 holds nothing when the service is down, and marks the text unscanned', :aggregate_failures do
    stub_request(:post, endpoint).to_timeout

    post = post_saying('Anything')
    5.times { perform_enqueued_jobs(only: described_class) }

    expect(scan_of(post)).to be_status_unscanned
    expect(post).not_to be_held
  end

  it 'keeps a reviewer’s release when a verdict arrives late, and keeps the local finding', :aggregate_failures do
    create(:better_together_monitoring_rule, platform:, value: 'threat', severity: 'high', category: 'harassment')
    answer(verdict: 'flagged', severity: 'high')
    post = post_saying('a threat')
    reviewer = create(:better_together_person)
    BetterTogether::ContentMonitoring::Review.new(report_of(post).safety_case, reviewer).release

    perform_enqueued_jobs(only: described_class)

    expect(post).not_to be_held
    expect(report_of(post).safety_case).to be_status_closed_no_action
    expect(report_of(post)).to have_attributes(category: 'harassment')
  end

  it 'adds a provider finding to the local one without replacing it', :aggregate_failures do
    create(:better_together_monitoring_rule, platform:, value: 'lottery', category: 'fraud')
    answer(verdict: 'flagged', category: 'other', severity: 'low')
    post = post_saying('lottery')

    perform_enqueued_jobs(only: described_class)

    expect(report_of(post).category).to eq('fraud')
    expect(report_of(post).reason).to include('lottery', I18n.t('better_together.monitoring_rules.matches.provider'))
  end

  it 'withdraws a message already on screen when a verdict holds it' do
    answer(verdict: 'flagged', severity: 'high')
    message = create(:better_together_message, sender: author, content: 'words')
    allow(Turbo::StreamsChannel).to receive(:broadcast_remove_to)

    perform_enqueued_jobs(only: described_class)

    expect(message).to be_held
    expect(Turbo::StreamsChannel).to have_received(:broadcast_remove_to).at_least(:once)
  end

  it 'drops a scan that can never be answered' do
    post = post_saying('first words')
    scan = scan_of(post)
    post.update_column(:creator_id, author.id) # rubocop:disable Rails/SkipsModelValidations
    platform.update!(content_monitoring_provider: nil)

    described_class.perform_now(scan.id)

    expect(BetterTogether::MonitoringScan.where(id: scan.id)).to be_empty
  end

  it 'sends nothing for words already sent' do
    answer(verdict: 'clean')
    post = post_saying('Once')
    perform_enqueued_jobs(only: described_class)

    post.save!
    perform_enqueued_jobs(only: described_class)

    expect(a_request(:post, endpoint).with(body: /Once/)).to have_been_made.once
  end

  it 'AC-S9 sends nothing to a third party' do
    BetterTogether::ContentMonitoring.register_provider(
      BetterTogether::ContentMonitoring::WebhookProvider.new(name: 'stub', endpoint:, secret: 's' * 32,
                                                             hosting: :third_party)
    )

    expect { post_saying('Private words') }.not_to have_enqueued_job(described_class)
  end

  it 'sends nothing when no provider is chosen or a packet is being planted' do
    BetterTogether::ContentMonitoring.skip { post_saying('Planted') } # rubocop:disable RSpec/SkipBlockInsideExample
    platform.update!(content_monitoring_provider: nil)
    post_saying('Unscanned by choice')

    expect(BetterTogether::MonitoringScan.count).to eq(0)
  end
end
