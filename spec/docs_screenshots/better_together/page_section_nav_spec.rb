# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for the section menu band', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let!(:manager) { find_or_create_test_user('steward@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:host_platform) do
    configure_host_platform.tap do |platform|
      platform.update!(privacy: 'public', requires_invitation: false, allow_membership_requests: false,
                       settings: platform.settings.to_h.merge('theme' => {
                                                                'section_nav_bg' => '#fde2bd',
                                                                'section_nav_text' => '#3b2a20',
                                                                'section_nav_border' => '#ee722a'
                                                              }))
    end
  end
  # Browser specs keep their records between examples, so the menu is reused and emptied.
  let(:nav) do
    BetterTogether::NavigationArea.i18n.find_by(name: 'About our society') ||
      create(:better_together_navigation_area, name: 'About our society', platform: host_platform)
  end
  let!(:page_record) { section_page('Our story') }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    BetterTogether::NavigationItem.where(navigation_area_id: nav.id).delete_all
    [page_record, section_page('Board'), section_page('By-laws')].each do |page|
      create(:better_together_navigation_item, navigation_area: nav, platform: host_platform, linkable: page,
                                               item_type: 'link', privacy: 'public', visible: true)
    end
  end

  after { Current.platform = nil }

  def section_page(title)
    create(:better_together_page, title:, platform: host_platform, privacy: 'public', published_at: 1.day.ago,
                                  sidebar_nav: nav, section_nav_placement: 'top')
  end

  def open_band
    visit better_together.render_page_path(page_record.slug, locale: I18n.default_locale)
    expect(page).to have_css('#page-section-nav a[aria-current="page"]')
  end

  def open_settings # rubocop:disable Metrics/AbcSize
    capybara_sign_in_user(manager.email, 'SecureTest123!@#')
    visit better_together.edit_platform_path(host_platform, locale: I18n.default_locale)
    find('#platform-appearance-tab').click
    expect(page).to have_css('#platform-appearance.show.active')
    page.execute_script("document.getElementById('platform-appearance').classList.remove('fade')")
    scroll_to(find('#platform_theme_section_nav_bg', visible: :all), align: :center)
    expect(page).to have_field('platform_theme_section_nav_bg', with: '#fde2bd')
    expect(page).to have_field('platform_theme_section_nav_text', with: '#3b2a20')
    expect(page).to have_field('platform_theme_section_nav_border', with: '#ee722a')
  end

  # The label and the control of one theme setting.
  def color_field(key)
    "#platform-theme-colors div:has(> .input-group > #platform_theme_#{key})"
  end

  def shoot(name, targets, title, text, &)
    callouts = targets.each_with_index.map do |(selector, label, note), index|
      { id: "#{name}_#{index + 1}", selector:, title: label, bullets: [note] }
    end
    metadata = { locale: I18n.default_locale, role: 'platform_organizer', feature_set: 'page_section_nav', flow: name,
                 source_spec: self.class.metadata[:file_path] }
    BetterTogether::CapybaraScreenshotEngine.capture(
      name, device: :both, metadata:, callouts:,
            narrative: { title:, audience: %w[organizer developer], journey_step: text,
                         callouts: callouts.map { |c| { id: c[:id], title: c[:title], description: c[:bullets].first } },
                         accessibility_notes: 'The band is a named navigation landmark; the current page is marked.' }, &
    )
    BetterTogether::CapybaraScreenshotEngine.capture("#{name}_plain", device: :both, metadata:, &)
  end

  it 'captures the band' do # rubocop:disable RSpec/NoExpectationExample
    targets = [['#page-section-nav', 'Section menu', 'The section name comes first, above the breadcrumbs.']]
    shoot('page_section_nav_band', targets, 'Section menu band',
          'The section name comes first, above the breadcrumbs.') { open_band }
  end

  it 'captures the theme colours' do # rubocop:disable RSpec/NoExpectationExample
    targets = [[color_field('section_nav_bg'), 'Background', 'Fills the band.'],
               [color_field('section_nav_text'), 'Text', 'Colours the section name and links.'],
               [color_field('section_nav_border'), 'Border', 'Draws the line under the band.']]
    shoot('page_section_nav_theme', targets, 'Section menu colours', 'Three optional theme colours.') { open_settings }
  end

  it 'has no accessibility violations in the band' do
    open_band

    expect(page).to be_axe_clean.within('#page-section-nav').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end
end
