# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for the banner header', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let!(:manager) { find_or_create_test_user('steward@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:theme) do
    { 'header_layout' => 'banner', 'content_width' => 'narrow', 'navbar_bg' => '#243542', 'navbar_link' => '#ffffff',
      'secondary' => '#243542', 'secondary_text' => '#ffffff', 'band' => '#f5f5f5', 'accent' => '#c9601a',
      'accent_dark' => '#b8480f', 'page_bg' => '#ffffff' }
  end
  let(:host_platform) do
    configure_host_platform.tap do |platform|
      platform.header_banner.attach(io: StringIO.new(banner_png), filename: 'banner.png', content_type: 'image/png')
      platform.update!(privacy: 'public', requires_invitation: false, allow_membership_requests: false,
                       settings: platform.settings.to_h.merge('theme' => theme))
    end
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    community = host_platform.community
    detail = community.contact_detail || community.create_contact_detail!
    %w[Facebook Instagram Flickr].each do |network|
      detail.social_media_accounts.find_or_create_by!(platform_name: network) do |account|
        account.handle = 'example'
        account.privacy = 'public'
      end
    end
  end

  after { Current.platform = nil }

  # A solid two-colour banner, built here so no binary fixture is needed.
  def banner_png(width = 720, height = 160) # rubocop:disable Metrics/AbcSize
    rows = Array.new(height) { |y| "\x00".b + ((y < height / 2 ? "\x24\x35\x42" : "\xEE\x72\x2A").b * width) }.join
    chunk = ->(type, data) { [data.bytesize].pack('N') + type + data + [Zlib.crc32(type + data)].pack('N') }
    "\x89PNG\r\n\x1A\n".b + chunk.call('IHDR'.b, [width, height, 8, 2, 0, 0, 0].pack('NNCCCCC')) +
      chunk.call('IDAT'.b, Zlib.deflate(rows)) + chunk.call('IEND'.b, ''.b)
  end

  def open_page
    visit better_together.new_user_session_path(locale: I18n.default_locale)
    expect(page).to have_css('#header-banner-home img')
  end

  def open_settings # rubocop:disable Metrics/AbcSize
    capybara_sign_in_user(manager.email, 'SecureTest123!@#')
    visit better_together.edit_platform_path(host_platform, locale: I18n.default_locale)
    find('#platform-appearance-tab').click
    expect(page).to have_css('#platform-appearance.show.active')
    page.execute_script("document.getElementById('platform-appearance').classList.remove('fade')")
    scroll_to(find('#platform_theme_header_layout', visible: :all), align: :center)
    expect(page).to have_select('platform_theme_content_width', selected: 'Narrow')
    expect(page).to have_select('platform_theme_header_layout', selected: 'Centred banner with social links')
  end

  def shoot(name, targets, title, text, device: :both, &)
    callouts = targets.each_with_index.map do |(selector, label, note), index|
      { id: "#{name}_#{index + 1}", selector:, title: label, bullets: [note] }
    end
    metadata = { locale: I18n.default_locale, role: 'platform_organizer', feature_set: 'theme_banner_header',
                 flow: name, source_spec: self.class.metadata[:file_path] }
    BetterTogether::CapybaraScreenshotEngine.capture(
      name, device:, metadata:, callouts:,
            narrative: { title:, audience: %w[organizer developer], journey_step: text,
                         callouts: callouts.map { |c| { id: c[:id], title: c[:title], description: c[:bullets].first } },
                         accessibility_notes: 'The banner is a named home link; social links are named and keyboard focusable.' }, &
    )
    BetterTogether::CapybaraScreenshotEngine.capture("#{name}_plain", device:, metadata:, &)
  end

  it 'captures the banner header' do # rubocop:disable RSpec/NoExpectationExample
    # Small screens move the social links from beside the banner to the menu bar.
    { desktop: '#header-banner-social', mobile: '#social-media-icons' }.each do |device, social|
      targets = [['#header-banner-home', 'Banner', 'The uploaded image, centred. It links home.'],
                 [social, 'Social links', 'The community accounts.']]
      shoot('theme_banner_header', targets, 'Banner header', 'Uploaded banner centred, with the community social links.', device:) { open_page }
    end
  end

  it 'captures the layout settings' do # rubocop:disable RSpec/NoExpectationExample
    targets = [['div:has(> #platform_theme_content_width)', 'Content width', 'How wide page content runs.'],
               ['div:has(> #platform_theme_header_layout)', 'Header layout', 'Default, or a banner with social links.']]
    shoot('theme_layout_fields', targets, 'Width and header layout', 'Two optional choices.') { open_settings }
  end

  it 'puts the account controls on the menu row on wide screens' do
    page.current_window.resize_to(1440, 900)
    open_page

    tops = page.evaluate_script(
      "['#top-nav', '#header-nav'].map(function (s) { var r = document.querySelector(s).getBoundingClientRect(); " \
      'return r.top + r.height / 2 })'
    )
    expect((tops.first - tops.last).abs).to be < 12
  end

  it 'has no accessibility violations in the header' do
    open_page

    expect(page).to be_axe_clean.within('#main-nav').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end
end
