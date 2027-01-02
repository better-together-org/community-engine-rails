# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::ContentMonitoring::Consent do
  include ActiveJob::TestHelper

  let(:platform) { configure_host_platform }
  let(:author) { create(:better_together_person) }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:job) { BetterTogether::ContentMonitoringScanJob }

  before do
    Current.platform = platform
    Current.person = author
    choose_scanner(platform)
  end

  after do
    BetterTogether.clear_adapters!(:content_monitoring)
    Current.platform = nil
  end

  def shared_post(**attributes)
    create(:better_together_post, :published, :public, platform:, community:, creator: author, author:, **attributes)
  end

  it 'AC-S10 sends nothing of a member who has not consented' do
    expect { shared_post }.not_to have_enqueued_job(job)
  end

  it 'AC-S10 sends what a consenting member shares, and stops when they withdraw', :aggregate_failures do
    described_class.give!(author, platform, 'outside')
    expect { shared_post }.to have_enqueued_job(job)

    described_class.withdraw!(author, platform)

    expect { shared_post }.not_to have_enqueued_job(job)
    expect(described_class.agreement_for(platform).agreement_participants.sole.withdrawn_at).to be_present
  end

  it 'AC-S10 does not send a scan queued before consent was withdrawn' do
    request = stub_request(:post, ContentMonitoringHelpers::SCANNER_ENDPOINT)
    described_class.give!(author, platform, 'outside')
    shared_post
    described_class.withdraw!(author, platform)

    perform_enqueued_jobs(only: job)

    expect(request).not_to have_been_requested
  end

  it 'lets a member consent again after withdrawing' do
    2.times { described_class.give!(author, platform, 'outside') && described_class.withdraw!(author, platform) }
    described_class.give!(author, platform, 'outside')

    expect(described_class.given?(author.id, platform, 'outside')).to be(true)
  end

  it 'holds consent for the one service named' do
    described_class.give!(author, platform, 'another')

    expect { shared_post }.not_to have_enqueued_job(job)
  end

  it 'AC-S9 never sends private content, drafts, private communities or direct messages', :aggregate_failures do
    described_class.give!(author, platform, 'outside')
    private_community = create(:better_together_community, platform:, privacy: 'private')

    expect { shared_post(privacy: 'private') }.not_to have_enqueued_job(job)
    expect { shared_post(published_at: nil) }.not_to have_enqueued_job(job)
    expect { shared_post(community: private_community) }.not_to have_enqueued_job(job)
    expect { create(:better_together_message, sender: author) }.not_to have_enqueued_job(job)
  end

  it 'AC-S9 sends a reply only where the post it answers is shared', :aggregate_failures do
    described_class.give!(author, platform, 'outside')
    open_post = shared_post
    closed_post = shared_post(privacy: 'private')

    expect { create(:comment, commentable: open_post, creator: author) }.to have_enqueued_job(job)
    expect { create(:comment, commentable: closed_post, creator: author) }.not_to have_enqueued_job(job)
  end

  it 'AC-S10 sends nothing someone else saved, co-wrote or that is held', :aggregate_failures do
    described_class.give!(author, platform, 'outside')
    create(:better_together_monitoring_rule, platform:, value: 'threat', severity: 'high')
    post = shared_post
    Current.person = create(:better_together_person)
    expect { post.update!(title: 'Rewritten by another') }.not_to have_enqueued_job(job)

    Current.person = author
    request = stub_request(:post, ContentMonitoringHelpers::SCANNER_ENDPOINT)
    held = shared_post(title: 'a threat')
    co_written = shared_post
    co_written.authorships.create!(author: create(:better_together_person))
    perform_enqueued_jobs(only: job)

    expect(held).to be_held
    expect(request.with(body: /a threat/)).not_to have_been_requested
    expect { co_written.update!(title: 'Again') }.not_to have_enqueued_job(job)
  end

  it 'AC-S9 does not send an offer made in response to a request', :aggregate_failures do
    described_class.give!(author, platform, 'outside')
    wanted = create(:better_together_joatu_request, platform:)
    offer = create(:better_together_joatu_offer, platform:, creator: author, privacy: 'community')
    BetterTogether::Joatu::ResponseLink.create!(source: wanted, response: offer, creator: author)

    expect(BetterTogether::ContentMonitoring::Shareable.shared?(offer.reload)).to be(false)
  end

  it 'sends a scheduled post when it is published', :aggregate_failures do
    described_class.give!(author, platform, 'outside')
    at = 1.day.from_now.change(usec: 0)

    expect { shared_post(published_at: at) }.to have_enqueued_job(job).at(at)
  end

  it 'keeps what was withdrawn when consent is given again' do
    described_class.give!(author, platform, 'outside')
    described_class.withdraw!(author, platform)
    again = described_class.give!(author, platform, 'outside')

    expect(again.audit_context['history'].sole['withdrawn_at']).to be_present
  end

  it 'backfills against the watch list without hiding anything, and never to a third party', :aggregate_failures do
    described_class.give!(author, platform, 'outside')
    old = BetterTogether::ContentMonitoring.skip { shared_post(title: 'Old lottery news') } # rubocop:disable RSpec/SkipBlockInsideExample
    create(:better_together_monitoring_rule, platform:, value: 'lottery', severity: 'high')
    Current.person = nil

    result = nil
    expect { result = BetterTogether::ContentMonitoring::Backfill.call(platform:, provider: true) }
      .not_to have_enqueued_job(job)
    expect(result[:failed]).to eq(0)
    expect(BetterTogether::Report.source_monitoring.count).to eq(1)
    expect(old.reload).not_to be_held
  end
end
