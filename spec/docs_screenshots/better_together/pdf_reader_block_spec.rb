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

  # Narrow screens follow the link to the full-window viewer, so only wide ones open it on the page.
  def show
    visit "/#{locale}/#{page_record.slug}"
    expect(page).to have_css('.pdf-reader-block[data-ready]', wait: 10)
    open_reader if page.evaluate_script('window.innerWidth') > 700
  end

  def open_reader
    click_link 'Read online'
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
    sleep 1
  end

  def capture(name, **, &)
    BetterTogether::CapybaraScreenshotEngine.capture(
      name, device: :both,
            metadata: { locale:, role: 'guest', feature_set: 'pdf_reader_block', flow: name,
                        source_spec: self.class.metadata[:file_path] },
            **, &
    )
  end

  it 'captures the reader' do # rubocop:disable RSpec/NoExpectationExample
    bullet = 'Read on the page, download, or go full screen.'
    capture('pdf_reader_block',
            callouts: [{ id: 'actions', selector: '.pdf-reader-block__actions', title: 'PDF reader', bullets: [bullet] }],
            narrative: { title: 'PDF reader block', audience: %w[community_member platform_organizer],
                         journey_step: 'Read a PDF', callouts: [{ id: 'actions', title: 'PDF reader', description: bullet }],
                         accessibility_notes: 'The button reports whether the reader is open and the frame is titled.' }) do
      show
    end
  end

  it 'captures the plain reader' do # rubocop:disable RSpec/NoExpectationExample
    capture('pdf_reader_block_plain') { show }
  end

  it 'captures the file picker on the block editor' do # rubocop:disable RSpec/NoExpectationExample
    capture(ENV.fetch('PICKER_SHOT', 'pdf_reader_block_picker')) { visit_picker }
  end
end
