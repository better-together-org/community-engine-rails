# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Hazard alerts on settlement pages', :hazard_pages do
  let(:locale) { I18n.default_locale }
  let(:settlement) { create(:geography_settlement) }
  let(:section) { Nokogiri::HTML(response.body).at_css('#hazard-alerts') }

  before { configure_host_platform }

  def show(page_locale: locale)
    get better_together.geography_settlement_path(settlement, locale: page_locale)
  end

  it 'shows nothing for a settlement no source covers' do
    show

    expect(response).to have_http_status(:ok)
    expect(section).to be_nil
  end

  it 'says there are no alerts, and when it checked' do
    seed_hazard_coverage(settlement)

    show

    expect(section['data-status']).to eq('clear')
    expect(section.at_css('#hazard-alerts-clear').text).to include('No alerts in effect. Last checked')
    expect(section.at_css('a.hazard-alerts-official-link')['href']).to eq('https://weather.gc.ca/?layers=alert')
  end

  it 'lists the most serious level first, with its label, area, text and unknown levels on top' do
    source = seed_hazard_coverage(settlement).source
    %w[statement orange red].each { |level| seed_hazard_alert(source, level) }
    seed_hazard_alert(source, nil)

    show

    expect(section.css('.hazard-alert').map { |node| node['data-level'] }).to eq(%w[unknown red orange statement])
    expect(section.css('.hazard-alert-level').map { |node| node.text.strip }).to include('Red', 'Orange')
    expect(section.at_css('.hazard-alert-area').text).to eq('Corner Brook and vicinity')
    expect(section.at_css('details.hazard-alert-text').text).to include('Travel may be hazardous')
    expect(section.at_css('#hazard-alerts-clear')).to be_nil
  end

  it 'warns when the last check is old and never says there are no alerts' do
    seed_hazard_coverage(settlement, checked_at: 30.minutes.ago)

    show

    expect(section['data-status']).to eq('out_of_date')
    expect(section.at_css('#hazard-alerts-out-of-date').text).to include('may be out of date')
    expect(section.text).not_to include('No alerts in effect')
  end

  it 'marks English alert text on a page in a language the source does not publish' do
    seed_hazard_alert(seed_hazard_coverage(settlement).source, 'yellow')

    show(page_locale: 'es')

    expect(section.at_css('.hazard-alert-title')['lang']).to eq('en')
    expect(section.at_css('h2').text).to eq('Alertas oficiales')
  end

  it 'shows the alerts on the weather tab too, with its own ids' do
    seed_hazard_alert(seed_hazard_coverage(settlement).source, 'yellow')
    create(:weather_location, settlement:)

    get better_together.weather_geography_settlement_path(settlement, locale:)

    expect(Nokogiri::HTML(response.body).at_css('#weather-hazard-alerts .hazard-alert')).to be_present
  end

  it 'shows nothing once alerts are switched off' do
    seed_hazard_alert(seed_hazard_coverage(settlement).source, 'red')
    BetterTogether::HazardAlerts::Source.find_each { |source| source.update!(enabled: false) }

    show

    expect(section).to be_nil
  end
end
