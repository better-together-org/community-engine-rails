# frozen_string_literal: true

require 'rails_helper'
require_relative 'journey_helpers'

RSpec.describe 'Hazard alerts walk: what host stewards do', :hazard_pages, :hazard_walk, :js, :no_auth,
               :weather_stewards, retry: 0 do
  let!(:settlement) { create(:geography_settlement, name: 'Corner Brook') }

  around do |example|
    original = BetterTogether.hazard_alerts_enabled
    example.run
  ensure
    BetterTogether.hazard_alerts_enabled = original
    # The host platform row outlives the example, so put its switch back.
    BetterTogether::Platform.where(host: true).find_each do |platform|
      platform.hazard_alerts_enabled = true
      platform.save!(validate: false)
    end
  end

  # Home > avatar menu > host dashboard > weather and alerts, by clicking only.
  def reach_weather(id)
    open_host_dashboard
    state(id, 'nav_dashboard', sizes: ['desktop'], audit: false)
    phone_dashboard(id)
    find('#host-dashboard-weather-link').click
    expect(page).to have_css('#hazard-alerts-management', wait: 15)
  end

  def phone_dashboard(id)
    device('mobile')
    sleep 0.5
    check("#{id} dashboard link shows on a phone") { expect(page).to have_css('#host-dashboard-weather-link') }
    phone_shot(id, 'phone_dashboard')
    device('desktop')
  end

  def refused(id, user, label)
    user ? sign_in_as(user) : signed_out
    visit '/en/host/weather' # DIRECT: refused roles have no link
    sleep 1
    check("#{id} #{label} is refused") do
      expect(page).to have_no_css('#hazard-alerts-management')
      expect(page).to have_no_text(/eccc-nl|Environment and Climate Change Canada \(NL\)/)
    end
    state(id, "refused_#{label}", sizes: ['desktop'], audit: false)
    refused_confirm_step(id, label) if id == 'AC11'
  end

  def refused_confirm_step(id, label)
    visit '/en/host/weather/alerts/switch/confirm?enabled=false' # DIRECT
    check("#{id} #{label} cannot open the confirm step") { expect(page).to have_no_css('#weather-confirm-btn') }
  end

  def user_for(user)
    user.update!(password: HazardWalkHelpers::PASSWORD)
    user
  end

  it "AC10 shows a host steward each source's last check, last error and covered settlements" do
    sign_in_as(steward)
    reach_empty = lambda do
      visit '/en/host/weather' # DIRECT
      expect(page).to have_css('#hazard-alerts-management')
    end
    reach_empty.call
    check('AC10 empty state') { expect(page).to have_css('#hazard-alerts-sources-empty', text: 'No alert source') }
    state('AC10', 'empty')

    source = seed_hazard_coverage(settlement).source
    ['Deer Lake', 'Pasadena', 'Steady Brook', 'Massey Drive', 'Humber Arm South on the Long Western Shore'].each do |name|
      create(:hazard_alerts_coverage, source:, settlement: create(:geography_settlement, name:),
                                      area_codes: [HazardAlertPageSeed::ZONE])
    end
    source.record_error!("The feed did not answer in time: #{'https://api.weather.gc.ca/collections/alerts/' * 8}")
    quiet = create(:hazard_alerts_source, identifier: 'second-source-with-a-very-long-identifier-for-layout',
                                          provider_key: 'environment_canada', config: { 'province' => 'NS' },
                                          last_success_at: nil)

    sign_in_as(steward)
    reach_weather('AC10')
    check('AC10 rows') do
      within("#better_together_hazard_alerts_source_#{source.id}, ##{ActionView::RecordIdentifier.dom_id(source)}") do
        expect(page).to have_text(source.display_name)
        expect(page).to have_css('.hazard-alerts-source-settlements', text: /Corner Brook.*Deer Lake/m)
        expect(page).to have_css('.hazard-alerts-source-error', text: 'did not answer')
        expect(page).to have_css('td', minimum: 5)
      end
      within("##{ActionView::RecordIdentifier.dom_id(quiet)}") do
        expect(page).to have_css('.hazard-alerts-source-settlements', text: 'None')
      end
    end
    state('AC10', 'sources')
    dark_state('AC10', 'sources')
    keyboard('AC10 source switch', '.hazard-alerts-source-toggle-btn')
    %w[fr es uk].each do |locale|
      switch_locale(locale)
      missing_translations("AC10 #{locale}")
      state('AC10', "sources_#{locale}")
    end

    refused('AC10', resident, 'resident')
    refused('AC10', user_for(weather_host_member), 'host_member')
    refused('AC10', user_for(weather_other_platform_steward), 'other_platform_steward')
    refused('AC10', nil, 'signed_out')
    finish('AC10')
  end

  it 'AC11 stops polling and display when alerts or a source are switched off' do
    source = seed_hazard_coverage(settlement).source
    seed_hazard_area(seed_hazard_alert(source, 'red'))
    calls = []
    provider = source.provider
    allow(BetterTogether::HazardAlerts::Registry).to receive(:build).and_return(provider)
    allow(provider).to receive(:fetch) do
      calls << 1
      BetterTogether::HazardAlerts::Providers::Result.new(alerts: [], complete: false)
    end
    poll = lambda do
      calls.clear
      BetterTogether::HazardAlerts::RefreshSourceJob.perform_now(source.id)
      calls.size
    end
    row = "##{ActionView::RecordIdentifier.dom_id(source)}"

    sign_in_as(steward)
    reach_weather('AC11')
    state('AC11', 'before')

    # One source: cancel first, then confirm.
    within(row) { find('.hazard-alerts-source-toggle-btn').click }
    check('AC11 source confirm states the effect') do
      expect(page).to have_css('#weather-confirm-effect', text: 'no longer checked')
    end
    state('AC11', 'confirm_source')
    dark_state('AC11', 'confirm_source')
    check('AC11 language switch keeps the confirm step meaning') do
      switch_locale('fr')
      missing_translations('AC11 confirm fr')
      state('AC11', 'confirm_source_fr')
      switch_locale('en')
      expect(page).to have_text("Turn off #{source.display_name}?")
    end
    visit '/en/host/weather' # DIRECT: recover from the language switch
    within(row) { find('.hazard-alerts-source-toggle-btn').click }
    check('AC11 cancel changes nothing') do
      first('main a', text: /cancel/i).click
      expect(page).to have_css('#hazard-alerts-management')
      expect(source.reload.enabled).to be(true)
    end
    within(row) { find('.hazard-alerts-source-toggle-btn').click }
    keyboard('AC11 confirm button', '#weather-confirm-btn')
    press(:enter)
    check('AC11 source off') do
      expect(page).to have_text("#{source.display_name} is off.")
      expect(source.reload.enabled).to be(false)
      expect(page).to have_css('#weather-audit-table .weather-audit-row', text: 'eccc-nl')
      expect(poll.call).to eq(0)
    end
    state('AC11', 'source_off')
    page.go_back
    check('AC11 back after confirming does not toggle again') do
      sleep 1
      expect(source.reload.enabled).to be(false)
    end
    state('AC11', 'source_off_back', audit: false)
    visit "/en/g/settlements/#{settlement.slug}" # DIRECT
    check('AC11 source off hides alerts') { expect(page).to have_no_css('#hazard-alerts') }
    state('AC11', 'settlement_source_off', audit: false)
    visit '/en/hazard-alerts' # DIRECT
    check('AC11 source off: alerts page shows nothing') { expect(page).to have_no_css('.hazard-alert') }
    state('AC11', 'region_source_off', audit: false)

    visit '/en/host/weather' # DIRECT
    within(row) { find('.hazard-alerts-source-toggle-btn').click }
    check('AC11 enable confirm') { expect(page).to have_text("Turn on #{source.display_name}?") }
    state('AC11', 'confirm_source_on')
    switch_locale('uk')
    check('AC11 enable confirm stays an enable after switching language') do
      name = I18n.with_locale(:uk) { source.display_name }
      expect(find('#weather-confirm-effect').text)
        .to eq(I18n.t('host_dashboard.hazard_alerts.confirm.source.enable_effect', locale: :uk, name:))
    end
    state('AC11', 'confirm_source_on_uk', audit: false)
    visit '/en/host/weather' # DIRECT
    within(row) { find('.hazard-alerts-source-toggle-btn').click }
    find('#weather-confirm-btn').click
    check('AC11 source on again') do
      expect(page).to have_text("#{source.display_name} is on.")
      expect(source.reload.enabled).to be(true)
    end

    # The whole feature.
    find('#hazard-alerts-feature-toggle-btn').click
    check('AC11 feature confirm states the effect') do
      expect(page).to have_css('#weather-confirm-effect', text: 'no alerts are shown')
    end
    state('AC11', 'confirm_feature')
    dark_state('AC11', 'confirm_feature')
    %w[es uk].each do |locale|
      switch_locale(locale)
      missing_translations("AC11 feature #{locale}")
      state('AC11', "confirm_feature_#{locale}", audit: false)
    end
    visit '/en/host/weather' # DIRECT
    find('#hazard-alerts-feature-toggle-btn').click
    find('#weather-confirm-btn').click
    check('AC11 feature off') do
      expect(page).to have_css('#hazard-alerts-feature-status', text: 'Off')
      expect(poll.call).to eq(0), 'the source is still fetched while hazard alerts are switched off'
    end
    state('AC11', 'feature_off')
    visit "/en/g/settlements/#{settlement.slug}" # DIRECT
    check('AC11 feature off hides alerts') { expect(page).to have_no_css('#hazard-alerts') }
    state('AC11', 'settlement_feature_off', audit: false)
    visit '/en/hazard-alerts' # DIRECT
    check('AC11 feature off: alerts page gone') { expect(page).to have_no_css('#hazard-alerts-page') }
    state('AC11', 'region_feature_off', audit: false)

    BetterTogether.hazard_alerts_enabled = false
    visit '/en/host/weather' # DIRECT
    check('AC11 server kill switch') do
      expect(page).to have_css('#hazard-alerts-feature-status', text: 'Forced off by the server')
      expect(page).to have_no_css('#hazard-alerts-feature-toggle-btn')
      expect(poll.call).to eq(0), 'the source is still fetched while the server forces hazard alerts off'
    end
    state('AC11', 'forced_off')
    BetterTogether.hazard_alerts_enabled = true

    visit '/en/host/weather' # DIRECT
    find('#hazard-alerts-feature-toggle-btn').click
    find('#weather-confirm-btn').click
    check('AC11 feature on again') { expect(page).to have_css('#hazard-alerts-feature-status', text: 'On') }
    state('AC11', 'feature_on', audit: false)
    visit "/en/g/settlements/#{settlement.slug}" # DIRECT
    check('AC11 alerts shown again') { expect(page).to have_css('#hazard-alerts .hazard-alert', count: 1) }

    refused('AC11', resident, 'resident')
    refused('AC11', user_for(weather_host_member), 'host_member')
    refused('AC11', user_for(weather_other_platform_steward), 'other_platform_steward')
    refused('AC11', nil, 'signed_out')
    finish('AC11')
  end
end
