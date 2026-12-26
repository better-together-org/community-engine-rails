# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Settlement hazard alerts', :accessibility, :hazard_pages, :js, retry: 0 do
  let(:settlement) { create(:geography_settlement) }

  before do
    configure_host_platform
    source = seed_hazard_coverage(settlement).source
    ['red', 'orange', 'yellow', 'statement', nil].each_with_index do |level, index|
      seed_hazard_area(seed_hazard_alert(source, level), index * 0.6)
    end
  end

  it 'draws each area on the map and names it when selected' do
    visit "/#{I18n.default_locale}/hazard-alerts"

    expect(page).to have_css('#hazard-alerts-map path.leaflet-interactive', count: 5, wait: 15)
    expect(page).to have_css('#hazard-alerts-legend .hazard-alerts-legend-item', count: 5)
    page.execute_script(<<~JS)
      const paths = document.querySelectorAll('#hazard-alerts-map path.leaflet-interactive')
      paths[paths.length - 1].dispatchEvent(new MouseEvent('click', { bubbles: true }))
    JS
    expect(page).to have_css('.leaflet-popup-content', text: 'Unclassified warning')
    expect(page).to be_axe_clean.within('#hazard-alerts-page').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  it 'shows every level without accessibility violations, on desktop and mobile' do
    visit "/#{I18n.default_locale}/g/settlements/#{settlement.slug}"

    expect(page).to have_css('#hazard-alerts .hazard-alert', count: 5)
    expect(page).to be_axe_clean.within('#hazard-alerts').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)

    size = page.current_window.size
    page.current_window.resize_to(390, 844)
    first('.hazard-alert-text summary').click
    expect(page).to have_text('Travel may be hazardous')
    expect(page).to be_axe_clean.within('#hazard-alerts').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  ensure
    page.current_window.resize_to(*size) if size
  end
end
