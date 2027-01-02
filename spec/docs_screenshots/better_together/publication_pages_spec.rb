# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/publication_pages_spec.rb'
RSpec.describe 'Documentation screenshots for publication pages', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  let(:locale) { I18n.default_locale }
  let(:host_platform) do
    configure_host_platform.tap { |platform| platform.update!(host_url: 'http://www.example.com') }
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after { Current.platform = nil }

  # rubocop:disable-next Metrics/AbcSize
  def seed_issue
    build_published_issue(platform: host_platform).tap do |records|
      cover = Rails.root.join('../fixtures/files/publication_cover.png')
      records[:issue].update!(page_count: 30)
      records[:issue].cover_image.attach(io: cover.open, filename: 'cover.png', content_type: 'image/png')
      create(:better_together_publication_issue_page, issue: records[:issue], number: 3)
      editor = create(:better_together_person, platform: host_platform, name: 'Sam Editor', privacy: 'public')
      BetterTogether::Authorship.create!(authorable: records[:issue], author: editor,
                                         role: BetterTogether::Authorship::EDITOR_ROLE)
    end
  end

  # Each page is captured twice: annotated, then plain.
  # rubocop:disable-next Metrics/AbcSize, Metrics/ParameterLists
  def capture_page(name, path, selector, note, title:, ready: selector, extra: [], device: :both, &after_visit)
    callouts = [{ id: name, selector:, title:, bullets: [note] }, *extra]
    described = callouts.map { |callout| { id: callout[:id], title: callout[:title], description: callout[:bullets].first } }
    narrative = { title:, audience: %w[public], journey_step: 'Read an issue', callouts: described,
                  accessibility_notes: 'Headings, breadcrumbs and links are keyboard reachable.' }
    metadata = { locale:, role: 'anonymous', feature_set: 'publications', flow: 'read_issue',
                 source_spec: self.class.metadata[:file_path] }

    { '' => callouts, '_plain' => [] }.each do |variant, shown|
      BetterTogether::CapybaraScreenshotEngine.capture("#{name}#{variant}", device:, metadata:,
                                                                            callouts: shown, narrative:) do
        visit path
        expect(page).to have_css(ready)
        after_visit&.call
      end
    end
  end

  # Resized copies are made on first request, so the shot waits for them.
  def wait_for_image(selector)
    image = selector.include?('img') ? selector : "#{selector}, #{selector} img"
    Timeout.timeout(20) do
      sleep 0.1 until page.evaluate_script(<<~JS)
        [...document.querySelectorAll('#{image}')].filter((node) => node.tagName === 'IMG')
          .every((node) => node.complete && node.naturalWidth > 0)
      JS
    end
  end

  it 'captures the publication list' do # rubocop:disable RSpec/NoExpectationExample
    seed_issue
    capture_page('publications_index', better_together.publications_path(locale:), '#publications .card',
                 'Each publication the visitor may read.', title: 'Publications')
  end

  it 'captures a publication' do # rubocop:disable RSpec/NoExpectationExample
    seed_issue
    capture_page('publication_show', better_together.publication_path('field-notes', locale:), '#publication-volumes .card',
                 'Volumes, newest first, with cover and issue count.', title: 'Volumes')
  end

  it 'captures a volume' do # rubocop:disable RSpec/NoExpectationExample
    seed_issue
    capture_page('publication_volume', better_together.publication_volume_path('field-notes', 4, locale:),
                 '.publication-issue-summary',
                 'Each issue with its cover, date, editor, contents and file.', title: 'Issues') do
      expect(page).to have_css('.publication-issue-meta', text: 'Sam Editor')
    end
  end

  it 'captures an issue' do # rubocop:disable RSpec/NoExpectationExample
    seed_issue
    contents = { id: 'contents', selector: '#publication-overview', title: 'Contents',
                 bullets: ['Each article links to its page in the file.'] }
    capture_page('publication_issue', better_together.publication_issue_path('field-notes', 4, 2, locale:),
                 '.pdf-reader-block__actions', 'Read the file online or download it.', title: 'The file',
                                                                                       extra: [contents]) do
      wait_for_image('img.publication-issue-cover')
    end
  end

  it 'captures the contributors tab' do # rubocop:disable RSpec/NoExpectationExample
    seed_issue
    capture_page('publication_contributors', better_together.publication_issue_path('field-notes', 4, 2, locale:),
                 '#publication-contributors', 'Who worked on each page, with a picture of the page.',
                 title: 'Contributors', ready: '#publication-contributors-tab') do
      disable_transitions
      find('#publication-contributors-tab').click
      expect(page).to have_css('#publication-contributors.active .publication-page-thumb')
      wait_for_image('#publication-contributors .publication-page-thumb')
    end
  end

  it 'captures search results' do # rubocop:disable RSpec/NoExpectationExample
    seed_issue
    capture_page('publication_search', better_together.search_path(locale:, q: 'Chanterelle'), '.card',
                 'An article found by its title.', title: 'Search result')
  end

  # Wide screens open the reader under its button.
  def open_reader
    click_link 'Read online'
    within_frame(find('.pdf-reader-block__frame iframe')) { expect(page).to have_css('.textLayer span', wait: 20) }
    page.execute_script("document.querySelector('.pdf-reader-block__actions').scrollIntoView({block: 'start', behavior: 'instant'})")
    page.execute_script("window.scrollBy({top: -60, behavior: 'instant'})")
    expect(page).to have_css('.pdf-reader-block__open[aria-expanded="true"]')
  end

  # Narrow screens follow the link to the full-window viewer.
  def follow_to_viewer
    click_link 'Read online'
    expect(page).to have_css('#viewerContainer .textLayer span', wait: 20)
  end

  it 'captures the open reader' do # rubocop:disable RSpec/NoExpectationExample
    seed_issue
    path = better_together.publication_issue_path('field-notes', 4, 2, locale:)
    capture_page('publication_reader', path, '.pdf-reader-block__actions',
                 'The file opens below the button, which now closes it.',
                 title: 'Reader', ready: '.pdf-reader-block[data-ready]', device: :desktop) { open_reader }
    capture_page('publication_reader', path, '#viewerContainer', 'On a narrow screen the file fills the window.',
                 title: 'Reader', ready: '.pdf-reader-block[data-ready]', device: :mobile) { follow_to_viewer }
  end

  it 'captures the empty list' do # rubocop:disable RSpec/NoExpectationExample
    capture_page('publications_empty', better_together.publications_path(locale:), '#publications p',
                 'Shown when there is nothing to read.', title: 'No publications')
  end

  it 'captures a publication with no issues' do # rubocop:disable RSpec/NoExpectationExample
    create(:better_together_publication, title: 'New bulletin', identifier: 'new-bulletin',
                                         community: create(:better_together_community, platform: host_platform,
                                                                                       privacy: 'public'))
    capture_page('publication_empty', better_together.publication_path('new-bulletin', locale:),
                 '.container p.text-body-secondary', 'Shown before the first issue.', title: 'No issues yet')
  end
end
