# frozen_string_literal: true

require 'rails_helper'

# What people see on screen when text is checked, and what leaves the application while they do.
RSpec.describe 'Scanning providers and what people see', :js, :no_auth, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  let(:platform) { configure_host_platform }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:password) { 'SecureTest123!@#' }
  let(:member) { create(:better_together_user, :confirmed, password:) }
  let(:manager) { find_or_create_test_user('manager@example.test', password, :platform_manager) }
  let(:locale) { I18n.default_locale }
  let(:job) { BetterTogether::ContentMonitoringScanJob }

  before do
    Current.platform = platform
    Current.person = member.person
  end

  after do
    BetterTogether.clear_adapters!(:content_monitoring)
    Current.platform = Current.person = nil
  end

  def post_saying(title, privacy: 'public')
    create(:better_together_post, :published, platform:, community:, privacy:, title:,
                                              creator: member.person, author: member.person)
  end

  def read(post)
    visit better_together.post_path(post, locale:)
    expect(page).to have_text(post.title)
    expect(page).to have_no_css('.held-notice')
  end

  it 'AC-S6 leaves a low-severity match on view and queues it for review', :aggregate_failures do
    create(:better_together_monitoring_rule, platform:, value: 'lottery', severity: 'low')
    post = post_saying('Our lottery night')

    read(post)
    capybara_sign_in_user(manager.email, password)
    visit better_together.safety_cases_path(locale:)

    report = BetterTogether::Report.source_monitoring.find_by!(reportable: post)
    expect(page).to have_css("a[href*='#{report.safety_case.id}']")
  end

  it 'AC-S8 holds nothing through an outage or a forged callback', :aggregate_failures do
    choose_scanner(platform, hosting: :self_hosted, name: 'ours')
    stub_request(:post, ContentMonitoringHelpers::SCANNER_ENDPOINT).to_timeout
    post = post_saying('Seed swap')
    5.times { perform_enqueued_jobs(only: job) }
    read(post)

    path = better_together.content_monitoring_callback_path(provider: 'ours')
    body = { reference: BetterTogether::MonitoringScan.find_by!(scannable: post).id, verdict: 'flagged', severity: 'high' }.to_json
    answer = Net::HTTP.post(URI.join(page.server_url, path), body, 'Content-Type' => 'application/json',
                                                                   'X-BT-Webhook-Signature' => 'f' * 64,
                                                                   'X-BT-Webhook-Timestamp' => Time.now.utc.iso8601)

    expect(answer.code).to eq('401')
    read(post)
    expect(BetterTogether::Report.source_monitoring).to be_empty
  end

  it 'AC-S9 AC-S11 sends a third party shared words only, naming nobody', :aggregate_failures do
    sent = []
    stub_request(:post, ContentMonitoringHelpers::SCANNER_ENDPOINT)
      .to_return { |request| sent << request.body and { status: 200, body: { verdict: 'clean' }.to_json } }
    choose_scanner(platform)
    BetterTogether::ContentMonitoring::Consent.give!(member.person, platform, 'outside')
    private_post = post_saying('My private garden notes', privacy: 'private')
    shared = post_saying('Open garden day')
    perform_enqueued_jobs(only: job)

    capybara_sign_in_user(member.email, password)
    read(private_post)
    read(shared)

    expect(sent.size).to eq(1)
    expect(JSON.parse(sent.sole).keys).to contain_exactly('reference', 'text')
    expect(sent.sole).to include('Open garden day')
    expect(sent.sole).not_to include('private garden', member.email, member.person.name, member.person.id)
  end
end
