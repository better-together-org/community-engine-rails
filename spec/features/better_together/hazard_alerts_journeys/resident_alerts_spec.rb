# frozen_string_literal: true

require 'rails_helper'
require_relative 'journey_helpers'

RSpec.describe 'Hazard alerts walk: what residents see', :hazard_pages, :hazard_walk, :js, :no_auth, :weather_seed,
               retry: 0 do
  let!(:settlement) { create(:geography_settlement, name: 'Corner Brook') }
  let(:source) { seed_hazard_coverage(settlement).source }

  def official_url = 'https://weather.gc.ca/?layers=alert'

  it 'AC1 shows active alerts on the settlement page and weather tab' do
    seed_weather_panel(create(:weather_location, settlement:))
    long = ('Heavy blowing snow will reduce visibility to near zero in many places. ' * 40).strip
    alert = seed_hazard_area(seed_hazard_alert(source, 'orange'))
    alert.update!(texts: { 'en' => alert.texts['en'].merge('instruction' => 'Stay off the roads.') })
    seed_hazard_area(seed_hazard_alert(source, 'yellow', texts: { 'en' => {
                                         'title' => "Wind warning #{'for the whole western coast and the interior valleys ' * 4}".strip,
                                         'type_label' => 'Warning', 'area_name' => 'Supercalifragilisticexpialidocious-Baie ' * 5,
                                         'description' => "#{long}\n\n#{'x' * 120}"
                                       } }), 0.6)
    item = "#hazard-alert-#{alert.id}"

    sign_in_as(resident)
    check('AC1 phone menu leads to the alerts page') { reach_alerts_page_from_phone_menu('AC1') }
    reach_settlement(settlement)
    check('AC1 fields') do
      within("#hazard-alerts #{item}") do
        expect(page).to have_css('.hazard-alert-level', text: 'Orange')
        expect(page).to have_css('.hazard-alert-type', text: 'Warning')
        expect(page).to have_css('.hazard-alert-title', text: 'Snowfall warning')
        expect(page).to have_css('.hazard-alert-area', text: 'Corner Brook and vicinity')
        expect(page).to have_css('.hazard-alert-issued', text: 'Issued')
      end
      expect(page).to have_css("#hazard-alerts a.hazard-alerts-official-link[href='#{official_url}']")
    end
    state('AC1', 'settlement')

    keyboard('AC1 full text summary', '.hazard-alert-text summary')
    press(:enter)
    check('AC1 full text opens with Enter') { expect(page).to have_css('.hazard-alert-text[open]') }
    page.execute_script("document.querySelectorAll('.hazard-alert-text').forEach((d) => { d.open = true })")
    check('AC1 instruction shown') { expect(page).to have_text('Stay off the roads.') }
    state('AC1', 'full_text')
    dark_state('AC1', 'full_text') do
      page.execute_script("document.querySelectorAll('.hazard-alert-text').forEach((d) => { d.open = true })")
    end

    keyboard('AC1 weather tab', '#weather-tab, #about-tab')
    check('AC1 weather tab') do
      find('#weather-tab').click
      expect(page).to have_css('#weather-hazard-alerts .hazard-alert', count: 2, wait: 15)
      expect(page).to have_css('#weather-hazard-alerts a.hazard-alerts-official-link')
    end
    sleep 1
    state('AC1', 'weather_tab')

    sign_in_as(steward)
    check('AC1 steward reaches the settlement by clicking') do
      open_host_dashboard
      within('#geography-section') { click_link settlement.name, match: :first }
      expect(page).to have_css('#hazard-alerts .hazard-alert', count: 2)
    end
    state('AC1', 'steward_clicked')

    signed_out
    reach_settlement(settlement)
    check('AC1 signed out sees alerts') { expect(page).to have_css('#hazard-alerts .hazard-alert', count: 2) }
    state('AC1', 'signed_out', audit: false)

    %w[fr es uk].each do |locale|
      switch_locale(locale)
      missing_translations("AC1 #{locale}")
      state('AC1', "settlement_#{locale}")
    end
    finish('AC1')
  end

  it 'AC2 orders alerts by level rank, then type' do
    warning = lambda do |level, type, title|
      seed_hazard_alert(source, level, texts: { 'en' => { 'title' => title, 'type_label' => type } })
    end
    seed_hazard_alert(source, nil)
    warning.call('statement', 'Special statement', 'D statement')
    warning.call('yellow', 'Watch', 'C watch')
    warning.call('yellow', 'Advisory', 'B advisory')
    warning.call('red', 'Warning', 'A red')
    warning.call('orange', 'Warning', 'Orange one')
    # A level the provider did not declare is shown first by design (hazard_alerts_plan.md).
    expected = ['Unclassified warning', 'A red', 'Orange one', 'B advisory', 'C watch', 'D statement']

    sign_in_as(resident)
    reach_settlement(settlement)
    check('AC2 order on settlement') { expect(all('#hazard-alerts .hazard-alert-title').map(&:text)).to eq(expected) }
    state('AC2', 'order')
    find('#hazard-alerts-view-all').click
    expect(page).to have_css('#hazard-alerts-page')
    check('AC2 order on alerts page') { expect(all('#hazard-alerts-list .hazard-alert-title').map(&:text)).to eq(expected) }
    state('AC2', 'order_all')
    finish('AC2')
  end

  it 'AC3 draws polygons in level colours with a legend, and names them when selected' do
    %w[statement yellow orange red].each_with_index do |level, index|
      seed_hazard_area(seed_hazard_alert(source, level), index * 0.6)
    end

    sign_in_as(resident)
    reach_settlement(settlement)
    check('AC3 settlement map') do
      expect(page).to have_css('#hazard-alerts-map path.leaflet-interactive', count: 4, wait: 20)
      colours = all('#hazard-alerts-map path.leaflet-interactive').map { |path| path[:stroke].downcase }
      expect(colours).to contain_exactly('#5a6268', '#ffd700', '#ff8c00', '#b30000')
      expect(page).to have_css('#hazard-alerts-legend .hazard-alerts-legend-item', count: 4)
    end
    sleep 1
    state('AC3', 'settlement_map')
    find('#hazard-alerts-view-all').click
    check('AC3 region map') { expect(page).to have_css('#hazard-alerts-map path.leaflet-interactive', count: 4, wait: 20) }
    sleep 1
    state('AC3', 'region_map')
    check('AC3 click a shape') do
      all('#hazard-alerts-map path.leaflet-interactive').last.click
      expect(page).to have_css('.leaflet-popup-content', text: /warning.*\n?.*Red/mi)
    end
    sleep 0.5
    state('AC3', 'popup')

    device('mobile')
    page.refresh
    check('AC3 a phone that loads the page sees every area, and the popup of a tapped one') do
      expect(page).to have_css('#hazard-alerts-map path.leaflet-interactive', count: 4, wait: 20)
      sleep 1
      map_fit('AC3 loaded at 360px')
      all('#hazard-alerts-map path.leaflet-interactive').last.click
      expect(page).to have_css('.leaflet-popup-content')
      sleep 1
      map_fit('AC3 popup at 360px')
      full_shot('AC3', 'popup_loaded', 'mobile')
    end
    device('desktop')

    page.refresh
    expect(page).to have_css('#hazard-alerts-map path.leaflet-interactive', count: 4, wait: 20)
    check('AC3 keyboard: a map shape can be focused and selected') do
      expect(tab_reaches?('#hazard-alerts-map path.leaflet-interactive', limit: 90)).to be(true), 'Tab never reaches a shape'
      press(:enter)
      expect(page).to have_css('.leaflet-popup-content')
    end
    dark_state('AC3', 'region_map') do
      expect(page).to have_css('#hazard-alerts-map path.leaflet-interactive', count: 4, wait: 20)
      sleep 1
    end
    switch_locale('fr')
    check('AC3 fr popup') do
      expect(page).to have_css('#hazard-alerts-map path.leaflet-interactive', count: 4, wait: 20)
      sleep 1
      all('#hazard-alerts-map path.leaflet-interactive').last.click
      expect(page).to have_css('.leaflet-popup-content')
    end
    state('AC3', 'popup_fr')
    finish('AC3')
  end

  it 'AC4 maps and lists every active alert in the region on the alerts page' do
    other = create(:geography_settlement, name: 'Deer Lake')
    create(:hazard_alerts_coverage, source:, settlement: other, area_codes: ['fea1-999'])
    14.times do |index|
      level = %w[red orange yellow statement][index % 4]
      alert = seed_hazard_alert(source, level, area_codes: [index.even? ? HazardAlertPageSeed::ZONE : 'fea1-999'])
      seed_hazard_area(alert, index * 0.3) unless index == 13
    end

    sign_in_as(resident)
    reach_alerts_page(settlement)
    check('AC4 all listed and mapped') do
      expect(page).to have_css('#hazard-alerts-list .hazard-alert', count: 14)
      expect(page).to have_css('#hazard-alerts-map path.leaflet-interactive', count: 13, wait: 20)
    end
    sleep 1
    state('AC4', 'region_long')
    check('AC4 back returns to the settlement') do
      page.go_back
      expect(page).to have_css('h1.geography-settlement-name')
      page.go_forward
      expect(page).to have_css('#hazard-alerts-list .hazard-alert', count: 14)
      expect(page).to have_css('#hazard-alerts-map path.leaflet-interactive', count: 13, wait: 20)
      expect(page).to have_css('#hazard-alerts-map.leaflet-container', count: 1)
    end
    state('AC4', 'after_back', audit: false)
    signed_out
    visit '/en/hazard-alerts' # DIRECT
    check('AC4 signed out') { expect(page).to have_css('#hazard-alerts-list .hazard-alert', count: 14) }
    %w[fr es uk].each do |locale|
      switch_locale(locale)
      missing_translations("AC4 #{locale}")
      sleep 1
      state('AC4', "region_#{locale}")
    end
    finish('AC4')
  end

  it 'AC5 gives the map content as text, readable without colour' do
    %w[statement yellow orange red].each_with_index do |level, index|
      seed_hazard_area(seed_hazard_alert(source, level), index * 0.6)
    end

    sign_in_as(resident)
    reach_settlement(settlement)
    check('AC5 every map level and name is in the text list') do
      expect(page).to have_css('#hazard-alerts-map path.leaflet-interactive', count: 4, wait: 20)
      labels = all('#hazard-alerts-list .hazard-alert-level').map(&:text)
      expect(labels).to eq(%w[Red Orange Yellow Statement])
      expect(page).to have_css('#hazard-alerts-list .hazard-alert-area', count: 4)
      expect(all('#hazard-alerts-legend li').map { |li| li.text.strip }).to eq(labels)
    end
    page.execute_script("document.documentElement.style.filter = 'grayscale(1)'")
    state('AC5', 'greyscale_settlement')
    keyboard('AC5 view all link', '#hazard-alerts-view-all')
    press(:enter)
    check('AC5 Enter opens the alerts page') { expect(page).to have_css('#hazard-alerts-page') }
    keyboard('AC5 full alert', '.hazard-alert-text summary')
    press(:enter)
    check('AC5 full text by keyboard') { expect(page).to have_css('.hazard-alert-text[open]') }
    sleep 1
    state('AC5', 'region')
    dark_state('AC5', 'region') { sleep 2 }
    finish('AC5')
  end

  it 'AC6 says there are no alerts, with the time, after a recent check' do
    source
    uncovered = create(:geography_settlement, name: 'Pasadena')

    sign_in_as(resident)
    reach_settlement(settlement)
    check('AC6 settlement') do
      expect(page).to have_css('#hazard-alerts-clear', text: 'No alerts in effect. Last checked')
      expect(page).to have_css('#hazard-alerts a.hazard-alerts-official-link')
    end
    state('AC6', 'clear')
    dark_state('AC6', 'clear')
    keyboard('AC6 view all', '#hazard-alerts-view-all')
    press(:enter)
    check('AC6 region clear') { expect(page).to have_css('#hazard-alerts-clear', text: 'Last checked') }
    state('AC6', 'clear_region')
    %w[fr es uk].each do |locale|
      switch_locale(locale)
      missing_translations("AC6 #{locale}")
      state('AC6', "clear_region_#{locale}")
    end
    visit "/en/g/settlements/#{uncovered.slug}" # DIRECT
    check('AC6 uncovered settlement claims nothing') { expect(page).to have_no_css('#hazard-alerts') }
    state('AC6', 'uncovered', audit: false)
    finish('AC6')
  end

  it 'AC7 says alerts may be out of date after 20 minutes and never says there are none' do
    source.update!(last_success_at: 19.minutes.ago)
    sign_in_as(resident)
    reach_settlement(settlement)
    check('AC7 19 minutes is still current') { expect(page).to have_css('#hazard-alerts-clear') }

    source.update!(last_success_at: 21.minutes.ago)
    page.refresh
    stale = lambda do |scope|
      expect(page).to have_css('#hazard-alerts-out-of-date', text: 'Alerts may be out of date')
      expect(page).to have_no_css('#hazard-alerts-clear')
      expect(page).to have_css("#{scope} a.hazard-alerts-official-link")
    end
    check('AC7 settlement, no alerts') { stale.call('#hazard-alerts') }
    state('AC7', 'stale_empty')
    dark_state('AC7', 'stale_empty')
    find('#hazard-alerts-view-all').click
    check('AC7 region') { stale.call('#hazard-alerts-page') }
    state('AC7', 'stale_region')

    seed_hazard_alert(source, 'red')
    page.refresh
    check('AC7 stored alert still listed with the warning') do
      stale.call('#hazard-alerts-page')
      expect(page).to have_css('#hazard-alerts-list .hazard-alert', count: 1)
    end
    state('AC7', 'stale_with_alert')
    %w[fr es uk].each do |locale|
      switch_locale(locale)
      missing_translations("AC7 #{locale}")
      state('AC7', "stale_#{locale}")
    end

    source.update!(last_success_at: nil)
    visit "/en/g/settlements/#{settlement.slug}" # DIRECT
    check('AC7 never checked') { stale.call('#hazard-alerts') }
    state('AC7', 'never_checked', audit: false)
    finish('AC7')
  end

  it 'AC8 drops ended and expired alerts, and keeps them when a fetch fails' do
    ended = seed_hazard_alert(source, 'red')
    expired = seed_hazard_alert(source, 'orange')
    seed_hazard_alert(source, 'yellow')

    sign_in_as(resident)
    reach_settlement(settlement)
    check('AC8 before') { expect(page).to have_css('#hazard-alerts .hazard-alert', count: 3) }
    state('AC8', 'before')

    ended.update!(ended_at: Time.current)
    expired.update!(expires_at: 1.minute.ago)
    page.refresh
    check('AC8 ended and expired gone') do
      expect(page).to have_css('#hazard-alerts .hazard-alert-title', count: 1, text: 'Wind warning')
    end
    state('AC8', 'after_end')

    provider = source.provider
    allow(provider).to receive(:fetch).and_raise('feed down')
    allow(BetterTogether::HazardAlerts::Registry).to receive(:build).and_return(provider)
    checked = source.reload.last_success_at
    BetterTogether::HazardAlerts::RefreshSource.call(source)
    page.refresh
    check('AC8 failed fetch keeps the stored alert') do
      expect(source.reload.last_error).to include('feed down')
      expect(source.last_success_at).to eq(checked)
      expect(page).to have_css('#hazard-alerts .hazard-alert', count: 1)
    end
    state('AC8', 'after_failed_fetch')

    source.alerts.find_by!(level_key: 'yellow').update!(ended_at: Time.current)
    page.refresh
    check('AC8 all ended gives the clear state') { expect(page).to have_css('#hazard-alerts-clear') }
    state('AC8', 'all_ended', audit: false)
    finish('AC8')
  end

  it 'AC9 shows French official text, and English marked lang=en to es and uk readers' do
    english = { 'title' => 'Snowfall warning', 'type_label' => 'Warning', 'area_name' => 'Corner Brook and vicinity',
                'description' => 'Heavy snow expected.' }
    french = { 'title' => 'Avertissement de neige', 'type_label' => 'Avertissement',
               'area_name' => 'Corner Brook et les environs', 'description' => 'Forte neige prévue.' }
    seed_hazard_area(seed_hazard_alert(source, 'orange', texts: { 'en' => english, 'fr' => french }))

    sign_in_as(resident)
    reach_settlement(settlement)
    switch_locale('fr')
    missing_translations('AC9 fr')
    check('AC9 fr official text') do
      expect(page).to have_css('#hazard-alerts .hazard-alert-title', text: french['title'])
      expect(page).to have_no_css('#hazard-alerts .hazard-alert [lang]')
      expect(page).to have_css("#hazard-alerts a[href='https://meteo.gc.ca/?layers=alert']")
      find('#hazard-alerts .hazard-alert-text summary').click
      expect(page).to have_text('Forte neige prévue.')
    end
    state('AC9', 'fr')
    %w[es uk].each do |locale|
      switch_locale(locale)
      missing_translations("AC9 #{locale}")
      check("AC9 #{locale} English marked") do
        expect(page).to have_css('#hazard-alerts h3.hazard-alert-title[lang="en"]', text: english['title'])
        expect(page).to have_css('#hazard-alerts .hazard-alert-area[lang="en"]')
        expect(page).to have_css('#hazard-alerts .hazard-alert-type[lang="en"]')
        expect(page).to have_css('#hazard-alerts .hazard-alert-text div[lang="en"]', visible: :all)
        expect(page).to have_no_css('#hazard-alerts-heading', text: 'Official alerts')
      end
      find('#hazard-alerts .hazard-alert-text summary').click
      state('AC9', locale)
      dark_state('AC9', locale) if locale == 'uk'
      find('#hazard-alerts-view-all').click
      check("AC9 #{locale} alerts page") do
        expect(page).to have_css('#hazard-alerts-page .hazard-alert-title[lang="en"]')
        expect(page).to have_css('#hazard-alerts-map path.leaflet-interactive', count: 1, wait: 20)
      end
      sleep 1
      state('AC9', "#{locale}_region")
      page.go_back
    end
    finish('AC9')
  end
end
