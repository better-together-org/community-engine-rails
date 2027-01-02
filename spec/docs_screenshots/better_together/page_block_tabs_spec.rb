# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/page_block_tabs_spec.rb'
RSpec.describe 'Documentation screenshots for page block tabs', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let(:host_platform) do
    configure_host_platform.tap { |platform| platform.update!(privacy: 'public', host_url: 'http://www.example.com') }
  end
  let(:page_record) do
    create(:better_together_page, title: 'Spring issue', slug: 'spring-issue', privacy: 'public',
                                  published_at: 1.day.ago, platform: host_platform, show_title: true).tap do |record|
      { 'Overview' => '<ul><li>Message from the editor</li><li>Spring walks</li></ul>',
        'Contributors' => '<p>Ada Field wrote and photographed this issue.</p>' }.each_with_index do |(label, html), i|
        record.page_blocks.create!(position: i, block: create(:better_together_content_rich_text,
                                                              content_html: html, tab_label_en: label))
      end
    end
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    page_record
  end

  after { Current.platform = nil }

  def visit_tabs
    visit better_together.render_page_path(path: 'spring-issue', locale:)
    expect(page).to have_css('.page-block-tabs')
  end

  def visit_editor
    capybara_login_as_platform_manager
    visit better_together.edit_content_block_path(page_record.blocks.first, locale:)
    expect(page).to have_css('.block-fields')
    centre_on_field
  end

  def centre_on_field
    selector = page.has_css?('.block-tab-label-field', wait: 1) ? '.block-tab-label-field' : '.block-fields'
    scroll_to(find(selector), align: :center)
    sleep 1
  end

  def capture(name, role:, **, &)
    BetterTogether::CapybaraScreenshotEngine.capture(
      name, device: :both,
            metadata: { locale:, role:, feature_set: 'page_block_tabs', flow: name,
                        source_spec: self.class.metadata[:file_path] },
            **, &
    )
  end

  def callout(id, selector, title, text)
    { callouts: [{ id:, selector:, title:, bullets: [text] }],
      narrative: { title:, audience: %w[visitor content_editor], journey_step: text,
                   callouts: [{ id:, title:, description: text }], accessibility_notes: 'Keyboard operable tabs.' } }
  end

  it 'captures the tabs' do # rubocop:disable RSpec/NoExpectationExample
    capture('page_block_tabs', role: 'visitor',
                               **callout('tabs', '.page-block-tabs__list', 'Page tabs', 'One tab per label.')) { visit_tabs }
  end

  it 'captures the plain tabs' do # rubocop:disable RSpec/NoExpectationExample
    capture('page_block_tabs_plain', role: 'visitor') { visit_tabs }
  end

  it 'captures the tab label field' do # rubocop:disable RSpec/NoExpectationExample
    capture('page_block_tab_label_field', role: 'platform_manager',
                                          **callout('field', '.block-tab-label-field', 'Tab label',
                                                    'Neighbouring labelled blocks become tabs.')) { visit_editor }
  end

  it 'captures the plain tab label field' do # rubocop:disable RSpec/NoExpectationExample
    capture(ENV.fetch('FIELD_SHOT', 'page_block_tab_label_field_plain'), role: 'platform_manager') { visit_editor }
  end
end
