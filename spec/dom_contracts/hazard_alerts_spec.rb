# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the alert section on settlement pages and the steward section.
RSpec.describe 'Hazard alerts DOM contract', :hazard_pages, :skip_host_setup, :weather_stewards, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }
  let(:settlement) { create(:geography_settlement) }
  let(:source) { seed_hazard_coverage(settlement).source }
  let(:page_html) { Nokogiri::HTML(response.body) }

  before { configure_host_platform }

  it 'identifies the section, each alert and its parts' do
    alert = seed_hazard_alert(source, 'orange')

    get better_together.geography_settlement_path(settlement, locale:)

    %w[#hazard-alerts #hazard-alerts-heading #hazard-alerts-list #hazard-alerts-sources].each do |selector|
      expect(page_html.at_css(selector)).to be_present, selector
    end
    item = page_html.at_css("#hazard-alert-#{alert.id}")
    %w[.hazard-alert-level .hazard-alert-type .hazard-alert-title .hazard-alert-area .hazard-alert-issued
       .hazard-alert-text].each { |selector| expect(item.at_css(selector)).to be_present, selector }
  end

  it 'identifies the steward section, its switch and each source row' do
    source
    sign_in weather_host_steward

    get better_together.host_dashboard_weather_path(locale:)

    %w[#hazard-alerts-management #hazard-alerts-management-heading #hazard-alerts-feature-status
       #hazard-alerts-feature-toggle-btn #hazard-alerts-sources-table .hazard-alerts-source-toggle-btn].each do |selector|
      expect(page_html.at_css(selector)).to be_present, selector
    end
  end
end
