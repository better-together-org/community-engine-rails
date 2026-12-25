# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for themed share buttons', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let!(:manager) { find_or_create_test_user('steward@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:theme) do
    { 'primary' => '#243542', 'primary_text' => '#ffffff', 'secondary' => '#243542', 'secondary_text' => '#ffffff',
      'accent' => '#c9601a', 'accent_dark' => '#b8480f', 'page_bg' => '#ffffff' }
  end
  let(:host_platform) do
    configure_host_platform.tap do |platform|
      platform.update!(privacy: 'public', requires_invitation: false, allow_membership_requests: false,
                       settings: platform.settings.to_h.merge('theme' => theme))
    end
  end
  let!(:page_record) do
    create(:better_together_page, title: 'Share this page', platform: host_platform, privacy: 'public',
                                  published_at: 1.day.ago)
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after { Current.platform = nil }

  def open_page
    visit better_together.render_page_path(page_record.slug, locale: I18n.default_locale)
    expect(page).to have_css('.social-share-buttons a.share-button')
    scroll_to(find('.social-share-buttons'), align: :center)
  end

  def open_settings # rubocop:disable Metrics/AbcSize
    capybara_sign_in_user(manager.email, 'SecureTest123!@#')
    visit better_together.edit_platform_path(host_platform, locale: I18n.default_locale)
    find('#platform-appearance-tab').click
    expect(page).to have_css('#platform-appearance.show.active')
    page.execute_script("document.getElementById('platform-appearance').classList.remove('fade')")
    scroll_to(find('#platform_theme_secondary', visible: :all), align: :center)
  end

  def shoot(name, selector, title, text, &)
    metadata = { locale: I18n.default_locale, role: 'platform_organizer', feature_set: 'theme_share_buttons',
                 flow: name, source_spec: self.class.metadata[:file_path] }
    BetterTogether::CapybaraScreenshotEngine.capture(
      name, device: :both, metadata:, callouts: [{ id: name, selector:, title:, bullets: [text] }],
            narrative: { title:, audience: %w[organizer developer], journey_step: text,
                         callouts: [{ id: name, title:, description: text }],
                         accessibility_notes: 'Each share button is a named link with a visible focus ring.' }, &
    )
    BetterTogether::CapybaraScreenshotEngine.capture("#{name}_plain", device: :both, metadata:, &)
  end

  it 'captures share buttons in the theme colours' do # rubocop:disable RSpec/NoExpectationExample
    shoot('theme_share_buttons', '.social-share-buttons', 'Share buttons',
          'Circles use the theme secondary colour.') { open_page }
  end

  it 'captures the secondary colour fields' do # rubocop:disable RSpec/NoExpectationExample
    shoot('theme_secondary_fields', '#platform_theme_secondary', 'Secondary colours',
          'Optional colour and text colour, with a contrast check.') { open_settings }
  end

  it 'has no accessibility violations in the share buttons' do
    open_page

    expect(page).to be_axe_clean.within('.social-share-buttons').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end
end
