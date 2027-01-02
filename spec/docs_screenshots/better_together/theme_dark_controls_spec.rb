# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c "RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/theme_dark_controls_spec.rb"
RSpec.describe 'Documentation screenshots for themed controls in dark mode', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :no_auth,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  let(:theme) do
    { 'primary' => '#243542', 'primary_text' => '#ffffff', 'secondary' => '#243542', 'secondary_text' => '#ffffff',
      'body_text' => '#222222', 'link' => '#b8480f' }
  end
  let!(:host_platform) do
    configure_host_platform.tap { |platform| platform.update!(privacy: 'public', theme:) }
  end
  let(:controls) do
    '<div id="theme-controls" class="container py-4 d-flex flex-wrap gap-3 align-items-center">' \
      '<a class="btn btn-outline-primary" href="#">Outline primary</a>' \
      '<a class="btn btn-outline-secondary" href="#">Outline secondary</a>' \
      '<span class="badge text-bg-secondary">Secondary badge</span></div>'
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after do
    host_platform.update!(theme: {})
    Current.platform = nil
  end

  def show_controls_in_dark_mode
    visit better_together.home_page_path(locale: I18n.default_locale)
    page.execute_script(<<~JS)
      document.documentElement.setAttribute('data-bs-theme', 'dark');
      document.querySelector('#main-content').innerHTML = #{controls.to_json};
    JS
    expect(page).to have_css('html[data-bs-theme="dark"] #theme-controls .btn', count: 2)
    sleep 1 # let the colour transition finish
  end

  it 'captures the controls' do # rubocop:disable RSpec/NoExpectationExample
    metadata = { locale: I18n.default_locale, role: 'visitor', feature_set: 'platform_theme',
                 flow: 'dark_controls', source_spec: self.class.metadata[:file_path] }
    title = 'Controls in dark mode'
    text = 'Outline buttons and badges stay readable with a dark theme secondary colour.'
    BetterTogether::CapybaraScreenshotEngine.capture(
      'theme_dark_controls', device: :both, metadata:,
                             callouts: [{ id: 'dark_controls', selector: '#theme-controls', title:, bullets: [text] }],
                             narrative: { title:, audience: %w[organizer developer], journey_step: text,
                                          callouts: [{ id: 'dark_controls', title:, description: text }],
                                          accessibility_notes: 'Control text meets WCAG AA contrast.' }
    ) { show_controls_in_dark_mode }
    BetterTogether::CapybaraScreenshotEngine.capture('theme_dark_controls_plain', device: :both, metadata:) do
      show_controls_in_dark_mode
    end
  end

  it 'keeps the controls readable' do
    show_controls_in_dark_mode

    expect(page).to be_axe_clean.within('#theme-controls').according_to(:wcag2aa)
  end
end
