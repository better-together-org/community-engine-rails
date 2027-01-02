# frozen_string_literal: true

require 'rails_helper'

# One real successful read per documented geography and operations endpoint.
RSpec.describe 'API contract conformance, geography and operations', :skip_host_setup, type: :request do
  let(:user) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:person) { user.person }
  let(:headers) { api_auth_headers(user) }
  let(:host) { BetterTogether::Platform.find_by(host: true) }

  before { configure_host_platform }

  def expect_readable(name, record) # rubocop:disable Metrics/AbcSize
    get "/api/v1/#{name}", headers: headers
    expect(response).to have_http_status(:ok), response.body
    expect(JSON.parse(response.body)['data']).not_to be_empty
    get "/api/v1/#{name}/#{record.id}", headers: headers
    expect(response).to have_http_status(:ok), response.body
  end

  %w[continent country region state settlement].each do |place|
    it "DOC-3 lists and shows geography #{place.pluralize} as documented" do
      expect_readable("geography_#{place.pluralize}", create(:"geography_#{place}"))
    end
  end

  it 'DOC-3 lists and shows quotas as documented' do
    quota = BetterTogether::Quota.create!(owner: person, quota_type: 'media_storage', limit: 100, period: 'cumulative', platform: host)
    balance = BetterTogether::QuotaBalance.create!(quota:, period_key: 'all', consumed: 1)
    usage = BetterTogether::QuotaUsage.create!(quota:, owner: person, quota_type: 'media_storage', amount: 1,
                                               period_key: 'all', event: 'settle', idempotency_key: SecureRandom.uuid, platform: host)

    expect_readable('quotas', quota)
    expect_readable('quota_balances', balance)
    expect_readable('quota_usages', usage)
  end

  it 'DOC-3 lists and shows short links and webhook endpoints as documented' do
    expect_readable('short_links', create(:better_together_short_link, creator: person))
    expect_readable('webhook_endpoints', create(:better_together_webhook_endpoint, person:, platform: host))
  end

  it 'DOC-3 shows the metrics summary as documented' do
    get '/api/v1/metrics/summary', headers: headers

    expect(response).to have_http_status(:ok), response.body
  end

  it 'DOC-3 lists and shows robots as documented' do
    allow(BetterTogether::FeatureGate).to receive(:enabled?).and_call_original
    allow(BetterTogether::FeatureGate).to receive(:enabled?).with('robot_api_access', anything).and_return(true)

    expect_readable('robots', create('better_together/robot', platform: host))
  end
end
