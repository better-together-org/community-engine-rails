# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::HazardAlerts::ScanJob do
  include ActiveJob::TestHelper

  let(:refresh_job) { BetterTogether::HazardAlerts::RefreshSourceJob }

  it 'queues nothing without a source' do
    expect { described_class.perform_later }.not_to have_enqueued_job
  end

  it 'queues a refresh per enabled source' do
    source = create(:hazard_alerts_source)
    create(:hazard_alerts_source, enabled: false)

    expect { described_class.perform_now }.to have_enqueued_job(refresh_job).with(source.id).exactly(:once)
  end

  it 'stops when the host switches alerts off' do
    create(:hazard_alerts_source)
    BetterTogether::Platform.find_by!(host: true).tap { |host| host.hazard_alerts_enabled = false }
                            .save!(validate: false)

    expect { described_class.perform_later }.not_to have_enqueued_job
  end

  it 'refreshes the source' do
    source = create(:hazard_alerts_source)
    provider_returns(alert_data('a'))

    refresh_job.perform_now(source.id)

    expect(source.alerts.count).to eq(1)
  end

  it 'is scheduled every five minutes' do
    schedule = YAML.load_file(BetterTogether::Engine.root.join('config/sidekiq_scheduler.yml'))

    expect(schedule['better_together:hazard_alerts:scan_5min']).to include('cron' => '*/5 * * * *',
                                                                           'class' => described_class.name)
  end
end
