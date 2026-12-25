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
    expect { shared_post(published_at: 1.day.from_now) }.not_to have_enqueued_job(job)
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

  it 'backfills against the watch list only unless the operator asks for the service', :aggregate_failures do
    described_class.give!(author, platform, 'outside')
    BetterTogether::ContentMonitoring.skip { shared_post(title: 'Old lottery news') } # rubocop:disable RSpec/SkipBlockInsideExample
    create(:better_together_monitoring_rule, platform:, value: 'lottery')

    expect { BetterTogether::ContentMonitoring::Backfill.call(platform:) }.not_to have_enqueued_job(job)
    expect(BetterTogether::Report.source_monitoring.count).to eq(1)
    expect { BetterTogether::ContentMonitoring::Backfill.call(platform:, provider: true) }.to have_enqueued_job(job)
  end
end
