# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Content monitoring callbacks', :no_auth do
  let(:platform) { configure_host_platform }
  let(:secret) { 's' * 32 }
  let(:provider) do
    BetterTogether::ContentMonitoring::WebhookProvider.new(name: 'stub', endpoint: 'https://scanner.example.test/scan',
                                                           secret:, hosting: :self_hosted)
  end
  let!(:held_post) do
    Current.platform = platform
    BetterTogether::ContentMonitoring.register_provider(provider)
    platform.update!(content_monitoring_provider: 'stub')
    create(:better_together_post, :published, :public, platform:, title: 'Words the service dislikes')
  end
  let(:scan) { BetterTogether::MonitoringScan.find_by!(scannable: held_post) }
  let(:verdict) { { reference: scan.id, verdict: 'flagged', category: 'hate_speech', severity: 'high' } }

  after do
    BetterTogether.clear_adapters!(:content_monitoring)
    Current.platform = nil
  end

  def deliver(body, timestamp: Time.current.utc.iso8601, signature: nil, name: 'stub')
    json = body.to_json
    post better_together.content_monitoring_callback_path(provider: name), params: json, headers: {
      'Content-Type' => 'application/json', 'X-BT-Webhook-Timestamp' => timestamp,
      'X-BT-Webhook-Signature' => signature || provider.signature(json, timestamp)
    }
  end

  it 'AC-S7 applies a signed verdict', :aggregate_failures do
    deliver(verdict)

    expect(response).to have_http_status(:ok)
    expect(held_post).to be_held
  end

  it 'AC-S8 refuses a forged, stale or unknown caller', :aggregate_failures do
    deliver(verdict, signature: 'f' * 64)
    expect(response).to have_http_status(:unauthorized)
    deliver(verdict, timestamp: 10.minutes.ago.utc.iso8601)
    expect(response).to have_http_status(:unauthorized)
    deliver(verdict, name: 'someone-else')
    expect(response).to have_http_status(:unauthorized)
    deliver(verdict.merge(reference: SecureRandom.uuid))
    expect(response).to have_http_status(:not_found)

    expect(held_post).not_to be_held
  end

  it 'AC-S8 takes one verdict, so a replay neither releases nor opens a second case', :aggregate_failures do
    deliver(verdict)
    deliver(verdict.merge(verdict: 'clean'))
    deliver(verdict)

    expect(scan.reload).to be_status_flagged
    expect(held_post).to be_held
    expect(BetterTogether::Report.source_monitoring.where(reportable: held_post).count).to eq(1)
  end

  it 'ignores a verdict about words since rewritten' do
    scan
    held_post.update!(title: 'Rewritten')

    deliver(verdict)

    expect(held_post).not_to be_held
  end
end
