# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'BetterTogether::Api::V1::MonitoringRules (AC-S3, AC-X5)', :no_auth do
  let!(:platform) { configure_host_platform }
  let(:url) { '/api/v1/monitoring_rules' }
  let(:manager) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let!(:rule) { create(:better_together_monitoring_rule, platform:, value: 'lottery') }

  def headers_for(user)
    api_auth_headers(user, token: api_sign_in_and_get_token(user))
  end

  def values
    JSON.parse(response.body)['data'].map { |item| item['attributes']['value'] }
  end

  it 'lets a reviewer list and add rules on this platform only', :aggregate_failures do
    create(:better_together_monitoring_rule, platform: create(:better_together_platform), value: 'elsewhere')
    headers = headers_for(manager)
    payload = { data: { type: 'monitoring_rules',
                        attributes: { kind: 'term', value: 'raffle', category: 'fraud', severity: 'high' } } }

    post url, params: payload.to_json, headers: headers
    expect(response).to have_http_status(:created)
    get url, headers: headers

    expect(values).to contain_exactly('lottery', 'raffle')
    expect(BetterTogether::MonitoringRule.find_by!(value: 'raffle').platform).to eq(platform)
  end

  it 'shows members nothing and lets them change nothing', :aggregate_failures do
    headers = headers_for(create(:better_together_user, :confirmed, password: 'SecureTest123!@#'))

    get url, headers: headers
    expect(response.body).not_to include('lottery')
    delete "#{url}/#{rule.id}", headers: headers

    expect(response.status).to be_in([403, 404])
    expect(rule.reload).to be_persisted
  end

  it 'requires signing in' do
    get url

    expect(response).to have_http_status(:unauthorized)
  end
end
