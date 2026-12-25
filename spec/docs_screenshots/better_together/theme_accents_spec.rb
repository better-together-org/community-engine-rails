# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for theme accents', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let!(:manager) { find_or_create_test_user('steward@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:theme) do
    { 'navbar_bg' => '#243542', 'navbar_link' => '#ffffff', 'nav_active_bg' => '#b8480f', 'nav_active_text' => '#ffffff',
      'footer_border' => '#ee722a', 'heading' => '#243542', 'heading_size' => 'compact', 'page_bg' => '#ffffff' }
  end
  let(:host_platform) do
    configure_host_platform.tap do |platform|
      platform.update!(privacy: 'public', requires_invitation: false, allow_membership_requests: false,
                       settings: platform.settings.to_h.merge('theme' => theme))
    end
  end
  let!(:page_record) do
    create(:better_together_page, title: 'Our story', platform: host_platform, privacy: 'public',
                                  published_at: 1.day.ago)
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    area = BetterTogether::NavigationArea.find_by(identifier: 'platform-header') ||
           create(:better_together_navigation_area, identifier: 'platform-header', visible: true)
    BetterTogether::NavigationItem.where(navigation_area_id: area.id).delete_all
    create(:better_together_navigation_item, navigation_area: area, platform: host_platform, linkable: page_record,
                                             item_type: 'link', privacy: 'public', visible: true)
  end

  after { Current.platform = nil }

  def open_page
    visit better_together.render_page_path(page_record.slug, locale: I18n.default_locale)
    expect(page).to have_css('#main-nav a.nav-link', text: page_record.title, visible: :all)
  end

  def open_settings # rubocop:disable Metrics/AbcSize
    capybara_sign_in_user(manager.email, 'SecureTest123!@#')
    visit better_together.edit_platform_path(host_platform, locale: I18n.default_locale)
    find('#platform-appearance-tab').click
    expect(page).to have_css('#platform-appearance.show.active')
    page.execute_script("document.getElementById('platform-appearance').classList.remove('fade')")
    scroll_to(find('#platform_theme_nav_active_bg', visible: :all), align: :center)
  end

  def shoot(name, selector, title, text, &)
    metadata = { locale: I18n.default_locale, role: 'platform_organizer', feature_set: 'theme_accents',
                 flow: name, source_spec: self.class.metadata[:file_path] }
    BetterTogether::CapybaraScreenshotEngine.capture(
      name, device: :both, metadata:, callouts: [{ id: name, selector:, title:, bullets: [text] }],
            narrative: { title:, audience: %w[organizer developer], journey_step: text,
                         callouts: [{ id: name, title:, description: text }],
                         accessibility_notes: 'The current menu item is marked by aria-current and by colour.' }, &
    )
    BetterTogether::CapybaraScreenshotEngine.capture("#{name}_plain", device: :both, metadata:, &)
  end

  it 'captures the themed menu, heading and footer' do # rubocop:disable RSpec/NoExpectationExample
    shoot('theme_accents_page', '#app-footer', 'Theme accents',
          'Current menu item, heading and footer border come from the theme.') { open_page }
  end

  it 'captures the new fields' do # rubocop:disable RSpec/NoExpectationExample
    shoot('theme_accents_fields', '#platform_theme_nav_active_bg', 'Menu, footer and heading',
          'Optional colours and choices, with contrast checks.') { open_settings }
  end

  it 'has no accessibility violations in the header and page' do
    open_page

    expect(page).to be_axe_clean.within('#main-nav, #main-content').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end
end
