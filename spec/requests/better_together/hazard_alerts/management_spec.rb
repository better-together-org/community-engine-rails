# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Host dashboard hazard alert management', :hazard_pages, :skip_host_setup, :weather_stewards do
  let(:locale) { I18n.default_locale }
  let(:settlement) { create(:geography_settlement, name: 'Corner Brook') }
  let!(:source) { seed_hazard_coverage(settlement).source }
  let(:page_html) { Nokogiri::HTML(response.body) }

  before { configure_host_platform }

  context 'when signed in as a host steward' do
    before { sign_in weather_host_steward }

    it 'shows each source with its settlements and last error' do
      source.record_error!('feed unavailable')

      get better_together.host_dashboard_weather_path(locale:)

      row = page_html.at_css('#hazard-alerts-sources-table tbody tr')
      expect(row.text).to include(source.display_name, 'Corner Brook', 'feed unavailable')
    end

    it 'switches a source off after a confirm step, and records it' do
      get better_together.confirm_host_dashboard_hazard_alerts_source_path(source, locale:, enabled: false)
      expect(page_html.at_css('#weather-confirm-btn')).to be_present
      expect(source.reload).to be_enabled

      patch better_together.host_dashboard_hazard_alerts_source_path(source, locale:), params: { enabled: false }

      expect(source.reload).not_to be_enabled
      expect(BetterTogether::Activity.where(key: 'hazard_alerts.source.toggled').count).to eq(1)
      follow_redirect!
      expect(Nokogiri::HTML(response.body).at_css('#weather-audit-table').text).to include('Alert source', 'eccc-nl')
    end

    it 'switches the whole feature off' do
      get better_together.confirm_host_dashboard_hazard_alerts_feature_path(locale:, enabled: false)
      expect(response).to have_http_status(:ok)

      patch better_together.host_dashboard_hazard_alerts_feature_path(locale:), params: { enabled: false }

      expect(BetterTogether::HazardAlerts.feature_enabled?).to be(false)
      expect(BetterTogether::Weather.feature_enabled?).to be(true)
    end
  end

  context 'when the server has alerts forced off' do
    around do |example|
      original = BetterTogether.hazard_alerts_enabled
      BetterTogether.hazard_alerts_enabled = false
      example.run
    ensure
      BetterTogether.hazard_alerts_enabled = original
    end

    it 'does not claim to turn them on' do
      sign_in weather_host_steward

      patch better_together.host_dashboard_hazard_alerts_feature_path(locale:), params: { enabled: true }

      expect(flash[:alert]).to include('forced off')
    end
  end

  it 'names a settlement whose alerts cannot be confirmed' do
    sign_in weather_host_steward
    create(:hazard_alerts_alert, source:, area_codes: [])

    get better_together.host_dashboard_weather_path(locale:)

    expect(page_html.at_css('.hazard-alerts-source-unplaceable').text).to include('Corner Brook')
  end

  it 'refuses a signed-in member who is not a steward' do
    sign_in create(:user)

    patch better_together.host_dashboard_hazard_alerts_source_path(source, locale:), params: { enabled: false }

    expect(source.reload).to be_enabled
  end
end
