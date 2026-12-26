# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Hazard alerts page and areas', :hazard_pages do
  let(:locale) { I18n.default_locale }
  let(:settlement) { create(:geography_settlement) }
  let(:source) { seed_hazard_coverage(settlement).source }
  let(:page_html) { Nokogiri::HTML(response.body) }

  before { configure_host_platform }

  def features
    JSON.parse(response.body).fetch('features')
  end

  it 'lists every current alert, with a map and legend' do
    seed_hazard_area(seed_hazard_alert(source, 'yellow'))
    seed_hazard_alert(source, 'red', area_codes: ['elsewhere'])

    get better_together.hazard_alerts_path(locale:)

    expect(page_html.css('#hazard-alerts-list .hazard-alert').map { |node| node['data-level'] }).to eq(%w[red yellow])
    expect(page_html.at_css('#hazard-alerts-map')).to be_present
    expect(page_html.css('.hazard-alerts-legend-item').map { |node| node.text.strip }).to eq(['Yellow'])
  end

  it 'credits one service once, however many sources use it' do
    source
    create(:hazard_alerts_source, identifier: 'eccc-ns', provider_key: 'environment_canada', config: { 'province' => 'NS' })

    get better_together.hazard_alerts_path(locale:)

    expect(page_html.css('.hazard-alerts-official-link').size).to eq(1)
  end

  it 'does not say there are no alerts when a source is stale' do
    source.update!(last_success_at: 1.hour.ago)

    get better_together.hazard_alerts_path(locale:)

    expect(page_html.at_css('#hazard-alerts-page')['data-status']).to eq('out_of_date')
    expect(page_html.text).not_to include('No alerts in effect')
  end

  it 'serves current areas as GeoJSON, most serious last' do
    seed_hazard_area(seed_hazard_alert(source, 'red'))
    seed_hazard_area(seed_hazard_alert(source, 'yellow'), 1)
    seed_hazard_area(seed_hazard_alert(source, 'orange', ended_at: Time.current), 2)

    get better_together.areas_hazard_alerts_path(locale:)

    expect(response.media_type).to eq('application/geo+json')
    expect(features.map { |feature| feature.dig('properties', 'level') }).to eq(%w[Yellow Red])
  end

  it 'limits areas to one settlement' do
    seed_hazard_area(seed_hazard_alert(source, 'red'))
    seed_hazard_area(seed_hazard_alert(source, 'yellow', area_codes: ['elsewhere']), 1)

    get better_together.areas_hazard_alerts_path(locale:, settlement_id: settlement.id)

    expect(features.map { |feature| feature.dig('properties', 'level') }).to eq(['Red'])
  end

  it 'is not there when no source is switched on' do
    source.update!(enabled: false)

    get better_together.hazard_alerts_path(locale:)

    expect(response).to have_http_status(:not_found)
  end
end
