# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the section menu band.
# Identifiers are targeted by spec/docs_screenshots/better_together/page_section_nav_spec.rb.
RSpec.describe 'Section menu band DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:section_name) { "About the society #{SecureRandom.hex(3)}" }
  let(:nav) { create(:better_together_navigation_area, name: section_name, platform:) }
  let(:page_record) do
    create(:better_together_page, platform:, privacy: 'public', published_at: 1.day.ago, sidebar_nav: nav,
                                  section_nav_placement: 'top')
  end

  before do
    create(:better_together_navigation_item, navigation_area: nav, platform:, linkable: page_record,
                                             item_type: 'link', privacy: 'public', visible: true)
    create(:better_together_navigation_item, navigation_area: nav, platform:, url: '/hidden', item_type: 'link',
                                             privacy: 'public', visible: false, title: 'Hidden entry')
  end

  def document
    get "/#{I18n.default_locale}/#{page_record.slug}"
    Nokogiri::HTML(response.body)
  end

  it 'puts the band above the breadcrumbs, names the section first and marks the current page' do
    html = document
    order = html.css('#page-section-nav, nav[aria-label="breadcrumb"], #sidebar_nav').map { |node| node['id'] }

    expect(order.first).to eq('page-section-nav')
    expect(order).not_to include('sidebar_nav')
    expect(html.at_css('#page-section-nav > div > *:first-child').text.strip).to eq(section_name)
    expect(html.at_css('#page-section-nav a[aria-current="page"]').text.strip).to eq(page_record.title)
    expect(html.at_css('#page-section-nav').text).not_to include('Hidden entry')
  end

  it 'links the section name to its own page instead of listing it twice' do
    nav.navigation_items.find_by(linkable: page_record).linkable.update!(title: section_name)
    html = document

    expect(html.css('#page-section-nav a').count { |link| link.text.strip == section_name }).to eq(1)
    expect(html.at_css('#page-section-nav-name a[aria-current="page"]')).to be_present
  end

  it 'keeps the side column by default' do
    page_record.update!(section_nav_placement: 'side')
    html = document

    expect(html.at_css('#page-section-nav')).to be_nil
    expect(html.at_css('#sidebar_nav')).to be_present
  end

  it 'offers the position on the page form and the colours in the theme settings' do
    get "/#{I18n.default_locale}/pages/#{page_record.slug}/edit"
    expect(Nokogiri::HTML(response.body).at_css('select#page_section_nav_placement')).to be_present

    get "/#{I18n.default_locale}/platforms/#{platform.slug}/edit"
    theme = Nokogiri::HTML(response.body)
    %w[section_nav_bg section_nav_text section_nav_border].each do |key|
      expect(theme.at_css("#platform_theme_#{key}")).to be_present
      expect(theme.at_css("#platform_theme_dark_#{key}")).to be_present
    end
    expect(theme.at_css('#platform-theme-contrast-section_nav_text-section-nav-bg')).to be_present
  end
end
