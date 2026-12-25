# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the person page: one tab and one pane per section the viewer gets, wired to the tabs controller.
RSpec.describe 'Person show tabs DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:person) { create(:better_together_person, privacy: 'public') }
  let(:page_html) { Nokogiri::HTML(response.body) }
  let(:tabs) { page_html.css('#profileTabs a.nav-link') }

  before { get better_together.person_path(person, locale: I18n.default_locale) }

  it 'gives the profile name a stable id' do
    expect(page_html.at_css('h1#profile-name')&.text&.strip).to eq(person.name)
  end

  it 'targets every tab at the tabs controller', :aggregate_failures do
    expect(tabs).not_to be_empty
    expect(page_html.css('#profileTabs [data-better_together--tabs-target="tab"]').size).to eq(tabs.size)
  end

  it 'links every tab to its own pane', :aggregate_failures do
    tabs.each do |tab|
      pane = page_html.at_css(tab['data-bs-target'])
      expect(pane).to be_present
      expect(tab['aria-controls']).to eq(pane['id'])
      expect(pane['aria-labelledby']).to eq(tab['id'])
    end
    expect(page_html.css('#profileSections .tab-content > [id]').size).to eq(tabs.size)
  end

  it 'activates exactly the about tab and pane', :aggregate_failures do
    expect(page_html.css('#profileTabs a.active').pluck('id')).to eq(['about-tab'])
    expect(page_html.css('#profileSections .tab-pane.active').pluck('id')).to eq(['about'])
  end

  it 'names the calendar tab after the person' do
    expect(page_html.at_css('#calendar-tab')['aria-label']).to include(person.name)
  end
end
