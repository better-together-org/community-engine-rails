# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/pdf_reader_block_spec.rb'
RSpec.describe 'Documentation screenshots for the PDF reader block', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:open_picker_selector) { '.ss-content[class*="ss-open"]' }

  let(:locale) { I18n.default_locale }
  let(:host_platform) do
    configure_host_platform.tap { |platform| platform.update!(privacy: 'public', host_url: 'http://www.example.com') }
  end
  let(:creator) { create(:better_together_user, :confirmed) }
  let(:upload) do
    create(:better_together_upload, creator: creator.person, privacy: 'public').tap do |record|
      record.file.attach(io: StringIO.new(sample_pdf), filename: 'newsletter.pdf', content_type: 'application/pdf')
    end
  end
  let(:page_record) do
    create(:better_together_page, title: 'Spring newsletter', privacy: 'public', published_at: 1.day.ago).tap do |page|
      page.page_blocks.create!(block: create(:content_pdf_reader_block, upload:, label_en: 'Spring newsletter'))
    end
  end

  # An imported file has no uploader, so it is offered only to those who manage the platform.
  let(:imported) do
    create(:better_together_upload, creator: nil, privacy: 'public', platform: host_platform,
                                    name: 'Imported newsletter, issue 1').tap do |record|
      record.file.attach(io: StringIO.new(sample_pdf), filename: 'issue-1.pdf', content_type: 'application/pdf')
    end
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    upload.file_content_security_downloadable?
  end

  after { Current.platform = nil }

  # Wide screens open the reader on the page; narrow ones follow the link to the full-window viewer.
  # rubocop:disable-next Metrics/AbcSize
  def show
    visit "/#{locale}/#{page_record.slug}"
    expect(page).to have_css('.pdf-reader-block[data-ready]', wait: 10)
    narrow = page.evaluate_script('window.innerWidth') <= 700
    click_link 'Read online'
    return expect(page).to have_css('#viewerContainer .textLayer span', wait: 20) if narrow

    within_frame(find('.pdf-reader-block__frame iframe')) { expect(page).to have_css('.textLayer span', wait: 20) }
    page.execute_script("document.querySelector('.pdf-reader-block').scrollIntoView({block: 'start', behavior: 'instant'})")
    page.execute_script("window.scrollBy({top: -60, behavior: 'instant'})")
  end

  def visit_picker
    imported
    capybara_login_as_platform_manager
    visit better_together.edit_content_block_path(page_record.blocks.first, locale:)
    expect(page).to have_css('.pdf-reader-block-fields .ss-main', wait: 10)
    scroll_to(find('.pdf-reader-block-fields'), align: :top)
    open_picker
  end

  def open_picker
    find('.pdf-reader-block-fields .ss-main').click
    expect(page).to have_css(open_picker_selector, text: 'Imported newsletter, issue 1', wait: 10)
  end

  def capture(name, device: :both, **, &)
    BetterTogether::CapybaraScreenshotEngine.capture(
      name, device:,
            metadata: { locale:, role: 'guest', feature_set: 'pdf_reader_block', flow: name,
                        source_spec: self.class.metadata[:file_path] },
            **, &
    )
  end

  def capture_reader(device, selector, bullet)
    callouts = [{ id: 'reader', selector:, title: 'PDF reader', bullets: [bullet] }]
    narrative = { title: 'PDF reader block', audience: %w[community_member platform_organizer], journey_step: 'Read a PDF',
                  callouts: [{ id: 'reader', title: 'PDF reader', description: bullet }],
                  accessibility_notes: 'The button reports whether the reader is open and the frame is titled.' }
    capture('pdf_reader_block', device:, callouts:, narrative:) { show }
  end

  it 'captures the reader' do # rubocop:disable RSpec/NoExpectationExample
    capture_reader(:desktop, '.pdf-reader-block__actions', 'Read on the page, download, or go full screen.')
    capture_reader(:mobile, '#viewerContainer', 'On a narrow screen the file fills the window.')
  end

  it 'captures the plain reader' do # rubocop:disable RSpec/NoExpectationExample
    capture('pdf_reader_block_plain') { show }
  end

  it 'captures the file picker on the block editor' do # rubocop:disable RSpec/NoExpectationExample
    bullet = 'Files on the platform, including imported ones, can be chosen.'
    capture(ENV.fetch('PICKER_SHOT', 'pdf_reader_block_picker'),
            callouts: [{ id: 'picker', selector: open_picker_selector, title: 'File picker', bullets: [bullet] }]) { visit_picker }
  end
end
