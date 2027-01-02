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

  def seed_issue
    build_published_issue(platform: host_platform).tap do |records|
      cover = Rails.root.join('../fixtures/files/publication_cover.png')
      records[:issue].update!(page_count: 30)
      records[:issue].cover_image.attach(io: cover.open, filename: 'cover.png', content_type: 'image/png')
      create(:better_together_publication_issue_page, issue: records[:issue], number: 3)
    end
  end

  # Each page is captured twice: annotated, then plain.
  def capture_page(name, path, selector, note, &after_visit)
    narrative = { title: 'Publications', audience: %w[public], journey_step: 'Read an issue',
                  callouts: [{ id: name, title: 'Publications', description: note }],
                  accessibility_notes: 'Headings, breadcrumbs and links are keyboard reachable.' }
    metadata = { locale:, role: 'anonymous', feature_set: 'publications', flow: 'read_issue',
                 source_spec: self.class.metadata[:file_path] }
    callouts = [{ id: name, selector:, title: 'Publications', bullets: [note] }]

    { '' => callouts, '_plain' => [] }.each do |variant, shown|
      BetterTogether::CapybaraScreenshotEngine.capture("#{name}#{variant}", device: :both, metadata:,
                                                                            callouts: shown, narrative:) do
        visit path
        expect(page).to have_css(selector)
        after_visit&.call
      end
    end
  end

  # The cover's resized copy is made on first request, so the shot waits for it.
  def wait_for_cover
    expect(page).to have_css('img.publication-issue-cover')
    Timeout.timeout(20) do
      sleep 0.1 until page.evaluate_script("document.querySelector('img.publication-issue-cover').naturalWidth > 0")
    end
  end

  it 'captures the publication list' do # rubocop:disable RSpec/NoExpectationExample
    seed_issue
    capture_page('publications_index', better_together.publications_path(locale:), '#publications .card',
                 'Each publication the visitor may read.')
  end

  it 'captures a publication' do # rubocop:disable RSpec/NoExpectationExample
    seed_issue
    capture_page('publication_show', better_together.publication_path('field-notes', locale:), '#publication-volumes .card',
                 'Volumes, newest first, with cover and issue count.')
  end

  it 'captures a volume' do # rubocop:disable RSpec/NoExpectationExample
    seed_issue
    capture_page('publication_volume', better_together.publication_volume_path('field-notes', 4, locale:),
                 '.publication-issue-summary',
                 'Each issue with its cover, date, editor, contents and file.')
  end

  it 'captures an issue' do # rubocop:disable RSpec/NoExpectationExample
    seed_issue
    capture_page('publication_issue', better_together.publication_issue_path('field-notes', 4, 2, locale:),
                 '.pdf-reader-block', 'Read or download the file; contents link to each article.') do
      wait_for_cover
    end
  end

  it 'captures the contributors tab' do # rubocop:disable RSpec/NoExpectationExample
    seed_issue
    capture_page('publication_contributors', better_together.publication_issue_path('field-notes', 4, 2, locale:),
                 '#publication-contributors-tab', 'Who worked on each page, with a picture of the page.') do
      find('#publication-contributors-tab').click
      expect(page).to have_css('#publication-contributors.active .publication-page-thumb')
    end
  end

  it 'captures search results' do # rubocop:disable RSpec/NoExpectationExample
    seed_issue
    capture_page('publication_search', better_together.search_path(locale:, q: 'Chanterelle'), '.card',
                 'An article found by its title.')
  end

  # Narrow screens follow the link to the full-window viewer, so only wide ones open it on the page.
  def open_reader
    return unless page.evaluate_script('window.innerWidth') > 700

    click_link 'Read online'
    within_frame(find('.pdf-reader-block__frame iframe')) { expect(page).to have_css('.textLayer span', wait: 20) }
    page.execute_script("document.querySelector('.pdf-reader-block__frame').scrollIntoView({block: 'start', behavior: 'instant'})")
  end

  it 'captures the open reader' do # rubocop:disable RSpec/NoExpectationExample
    seed_issue
    capture_page('publication_reader', better_together.publication_issue_path('field-notes', 4, 2, locale:),
                 '.pdf-reader-block[data-ready]', 'The file opens under its button.') { open_reader }
  end

  it 'captures the empty list' do # rubocop:disable RSpec/NoExpectationExample
    capture_page('publications_empty', better_together.publications_path(locale:), '#publications p',
                 'Shown when there is nothing to read.')
  end

  it 'captures a publication with no issues' do # rubocop:disable RSpec/NoExpectationExample
    create(:better_together_publication, title: 'New bulletin', identifier: 'new-bulletin',
                                         community: create(:better_together_community, platform: host_platform,
                                                                                       privacy: 'public'))
    capture_page('publication_empty', better_together.publication_path('new-bulletin', locale:), 'h1',
                 'Shown before the first issue.')
  end
end
