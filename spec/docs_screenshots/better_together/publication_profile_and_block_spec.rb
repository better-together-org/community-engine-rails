# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec \
#     spec/docs_screenshots/better_together/publication_profile_and_block_spec.rb'
RSpec.describe 'Documentation screenshots for publication credits and the issues block', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let(:host_platform) do
    configure_host_platform.tap { |platform| platform.update!(privacy: 'public', host_url: 'http://www.example.com') }
  end
  let!(:records) { build_published_issue(platform: host_platform) }
  let(:block) { create(:content_publication_issues_block, publication: records[:publication]) }
  let(:page_record) do
    create(:better_together_page, title: 'Read the latest', privacy: 'public', published_at: 1.day.ago).tap do |page|
      page.page_blocks.create!(block:)
    end
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after { Current.platform = nil }

  def capture(name, selector: nil, bullet: nil, title: nil, &)
    metadata = { locale:, role: 'platform_manager', feature_set: 'publications', flow: name,
                 source_spec: self.class.metadata[:file_path] }
    annotation = {}
    if selector
      annotation = {
        callouts: [{ id: name, selector:, title:, bullets: [bullet] }],
        narrative: { title:, audience: %w[community_member platform_organizer],
                     journey_step: bullet, callouts: [{ id: name, title:, description: bullet }],
                     accessibility_notes: 'Lists and headings keep their order for screen readers.' }
      }
    end
    BetterTogether::CapybaraScreenshotEngine.capture(name, device: :both, metadata:, **annotation, &)
  end

  def scroll_to_css(selector)
    page.execute_script('document.fonts.ready')
    page.execute_script("document.querySelector('#{selector}').scrollIntoView({block: 'start', behavior: 'instant'})")
    page.execute_script("window.scrollBy({top: -90, behavior: 'instant'})")
  end

  def show_profile
    capybara_login_as_platform_manager
    visit better_together.person_path(records[:writer], locale:)
    disable_transitions
    find('#contributions-tab').click
    expect(page).to have_css('.profile-publication-credit', wait: 10)
    scroll_to_css('#profileTabs')
  end

  def show_block
    visit "/#{locale}/#{page_record.slug}"
    expect(page).to have_css('.publication-issues-block-collection')
    scroll_to_css('.publication-issues-block-collection')
  end

  def show_editor
    capybara_login_as_platform_manager
    visit better_together.edit_content_block_path(block, locale:)
    expect(page).to have_css('.publication-issues-block-fields')
    scroll_to_css('.publication-issues-block-fields')
  end

  def show_picker
    capybara_login_as_platform_manager
    visit better_together.edit_page_path(page_record, locale:)
    open_block_tiles
    scroll_to_css('a[href*="PublicationIssuesBlock"]')
  end

  # The block tiles sit in a closed panel.
  def open_block_tiles
    find('[data-bs-target="#available-block-types"]').click
    expect(page).to have_css('#available-block-types.show', wait: 10)
  end

  {
    'publication_profile_credits' => [:show_profile, '.profile-publication-credits',
                                      'Issues and articles the viewer may read, with the roles held.',
                                      'Publication credits'],
    'publication_issues_block' => [:show_block, '.publication-issues-block-collection',
                                   'The latest published issues of one publication.', 'Latest issues'],
    'publication_issues_block_editor' => [:show_editor, '.publication-issues-block-fields',
                                          'Choose the publication and how many issues to show.', 'Block settings'],
    'publication_issues_block_picker' => [:show_picker, 'a[href*="PublicationIssuesBlock"]',
                                          'The new block among the others.', 'Publication issues block']
  }.each do |name, (show, selector, bullet, title)|
    it "captures #{name}" do # rubocop:disable RSpec/NoExpectationExample
      capture(name, selector:, bullet:, title:) { send(show) }
    end

    it "captures #{name} plain" do # rubocop:disable RSpec/NoExpectationExample
      capture("#{name}_plain") { send(show) }
    end
  end
end
