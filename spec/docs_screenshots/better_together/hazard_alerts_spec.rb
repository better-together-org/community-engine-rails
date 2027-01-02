# frozen_string_literal: true

# Capture command (run from repo root):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/hazard_alerts_spec.rb'
#
# Assets land in docs/screenshots/{desktop,mobile}/hazard_alerts_*.{png,json,narrative.yml}

require 'rails_helper'

RSpec.describe 'Documentation screenshots for hazard alerts',
               :docs_screenshot, :hazard_pages, :js, :skip_host_setup,
               retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:host_platform) do
    configure_host_platform.tap { |platform| platform.update!(privacy: 'public', requires_invitation: false) }
  end
  let(:settlement) { create(:geography_settlement, name: 'Corner Brook') }
  let(:source) { seed_hazard_coverage(settlement).source }
  # Room opened under the described element in annotated captures, so the callout hides nothing.
  let(:callout_gap) { '260px' }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    source
  end

  after { Current.platform = nil }

  # Each state is captured annotated and plain. The callout points at the element it describes.
  def capture(name, path, target, title, options = {})
    role = options.fetch(:role, 'visitor')
    anchor = options.fetch(:anchor, target)
    # Avoiding the header too leaves the gap below the anchor as the only free space.
    callouts = [{ id: name, selector: anchor, title:, bullets: [], avoid_selectors: ['#main-nav'] }]
    shoot("hazard_alerts_#{name}", path, target, role, callouts)
    shoot("hazard_alerts_#{name}_plain", path, target, role, [])
  end

  def shoot(file, path, target, role, callouts)
    title = "Hazard alerts: #{file.delete_prefix('hazard_alerts_').tr('_', ' ')}"
    BetterTogether::CapybaraScreenshotEngine.capture(file, device: :both, metadata: metadata_for(file, role),
                                                           narrative: narrative_for(title, role, callouts), callouts:) do
      open_page(path, target, role, callouts)
    end
  end

  def metadata_for(file, role)
    { locale: I18n.default_locale, role:, feature_set: 'hazard_alerts', flow: file,
      source_spec: self.class.metadata[:file_path] }
  end

  def narrative_for(title, role, callouts)
    { title:, audience: [role == 'visitor' ? 'end_user' : 'operator'], journey_step: title,
      callouts: callouts.map { |callout| callout.slice(:id, :title).merge(description: callout[:title]) },
      accessibility_notes: 'Each level has a text label; colour is never the only cue.' }
  end

  def open_page(path, target, role, callouts)
    reset_window
    capybara_login_as_platform_manager unless role == 'visitor'
    visit path
    expect(page).to have_css(target, wait: 15)
    callouts.each { |callout| open_gap(callout[:selector]) }
    show_whole_page
    wait_for_map
  end

  # The window outlives a capture, so start from the engine's own size each time.
  def reset_window
    window = page.current_window
    width = window.size.first
    window.resize_to(width, width > 1000 ? 1600 : 1400)
  end

  def open_gap(selector)
    page.execute_script(<<~JS, selector, callout_gap)
      document.querySelector(arguments[0]).style.setProperty('margin-bottom', arguments[1], 'important');
    JS
  end

  # A window as tall as the page: nothing has to scroll, so the header stays in the picture.
  def show_whole_page
    extra = page.evaluate_script('document.documentElement.scrollHeight - window.innerHeight').to_i
    return unless extra.positive?

    window = page.current_window
    width, height = window.size
    window.resize_to(width, height + extra)
  end

  # Tiles load after the shapes do, then fade in.
  def wait_for_map
    return unless page.has_css?('.hazard-alerts-map', wait: 0)

    expect(page).to have_css('.hazard-alerts-map path.leaflet-interactive', wait: 20)
    expect(page).to have_css('.hazard-alerts-map img.leaflet-tile-loaded', wait: 20)
    expect(page).to have_no_css('.hazard-alerts-map img.leaflet-tile:not(.leaflet-tile-loaded)', wait: 20)
    sleep 1
  end

  def settlement_path = "/#{I18n.default_locale}/g/settlements/#{settlement.slug}"

  it 'captures the clear state' do # rubocop:disable RSpec/NoExpectationExample
    capture('none', settlement_path, '#hazard-alerts-clear', 'No alerts in effect, with the time of the last check.')
  end

  it 'captures one alert' do # rubocop:disable RSpec/NoExpectationExample
    seed_hazard_alert(source, 'orange')
    capture('one', settlement_path, '.hazard-alert', 'One warning with its level, area and official link.')
  end

  it 'captures several levels' do # rubocop:disable RSpec/NoExpectationExample
    %w[statement yellow orange red].each { |level| seed_hazard_alert(source, level) }
    capture('several', settlement_path, '.hazard-alert', 'The most serious level comes first.')
  end

  it 'captures an unknown level' do # rubocop:disable RSpec/NoExpectationExample
    seed_hazard_alert(source, nil)
    capture('unknown_level', settlement_path, '.hazard-alert', 'A level we do not recognise is still shown.')
  end

  it 'captures the out of date notice' do # rubocop:disable RSpec/NoExpectationExample
    source.update!(last_success_at: 45.minutes.ago)
    capture('out_of_date', settlement_path, '#hazard-alerts-out-of-date', 'Says alerts may be out of date.')
  end

  it 'captures the alerts page with its map' do # rubocop:disable RSpec/NoExpectationExample
    seed_hazard_neighbours(source)
    %w[red orange yellow statement].zip([HazardAlertPageSeed::ZONE, *HazardAlertPageSeed::NEIGHBOURS.values]) do |level, zone|
      seed_hazard_area(seed_hazard_alert(source, level, area_codes: [zone]))
    end
    capture('map', "/#{I18n.default_locale}/hazard-alerts", '#hazard-alerts-map-figure',
            'Alert areas in their level colours, with a legend and a list.')
  end

  it 'captures the steward section' do # rubocop:disable RSpec/NoExpectationExample
    source.record_error!('The feed did not answer in time')
    capture('steward', "/#{I18n.default_locale}/host/weather", '#hazard-alerts-sources-region',
            'Stewards see each source, its settlements, last check and last error.',
            role: 'platform_steward')
  end
end
