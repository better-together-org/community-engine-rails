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

  # Two pages of text in a standard font, which the viewer draws with its own vendored fonts.
  def sample_pdf
    objects = ['<</Type/Catalog/Pages 2 0 R>>', '<</Type/Pages/Kids[3 0 R 5 0 R]/Count 2>>']
    %w[one two].each_with_index do |word, index|
      stream = "BT /F1 36 Tf 60 700 Td (Spring newsletter, page #{word}) Tj ET"
      objects << "<</Type/Page/Parent 2 0 R/MediaBox[0 0 612 792]/Contents #{4 + (index * 2)} 0 R" \
                 '/Resources<</Font<</F1<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>>>>>>>'
      objects << "<</Length #{stream.bytesize}>>\nstream\n#{stream}\nendstream"
    end
    assemble(objects)
  end

  def assemble(objects)
    pdf = +"%PDF-1.4\n"
    offsets = write_objects(pdf, objects)
    xref = pdf.bytesize
    pdf << "xref\n0 #{objects.size + 1}\n0000000000 65535 f \n"
    offsets.each { |offset| pdf << format("%010d 00000 n \n", offset) }
    pdf << "trailer\n<</Size #{objects.size + 1}/Root 1 0 R>>\nstartxref\n#{xref}\n%%EOF"
  end

  # Returns the byte position of each object, which the cross-reference table needs.
  def write_objects(pdf, objects)
    objects.each_with_index.map { |o, i| pdf.bytesize.tap { pdf << "#{i + 1} 0 obj\n#{o}\nendobj\n" } }
  end

  # Narrow screens follow the link to the full-window viewer; wide ones open it on the page.
  def show
    visit "/#{locale}/#{page_record.slug}"
    expect(page).to have_css('.pdf-reader-block[data-ready]', wait: 10)
    return open_reader if page.evaluate_script('window.innerWidth') > 700

    click_link 'Read online'
    expect(page).to have_css('#viewerContainer .textLayer span', text: 'Spring newsletter', wait: 20)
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
    expect(page).to have_css('.ss-content[class*="ss-open"] .ss-option', text: 'Imported newsletter, issue 1')
    sleep 1
  end

  def capture(name, device: :both, **, &)
    BetterTogether::CapybaraScreenshotEngine.capture(
      name, device:,
            metadata: { locale:, role: 'guest', feature_set: 'pdf_reader_block', flow: name,
                        source_spec: self.class.metadata[:file_path] },
            **, &
    )
  end

  def annotation(id, selector, title, text)
    { callouts: [{ id:, selector:, title:, bullets: [text] }],
      narrative: { title:, audience: %w[community_member platform_organizer], journey_step: text,
                   callouts: [{ id:, title:, description: text }],
                   accessibility_notes: 'The button reports whether the reader is open and the frame is titled.' } }
  end

  it 'captures the reader' do # rubocop:disable RSpec/NoExpectationExample
    capture('pdf_reader_block', device: :desktop,
                                **annotation('actions', '.pdf-reader-block__actions', 'PDF reader',
                                             'Read on the page, download, or go full screen.')) { show }
    capture('pdf_reader_block', device: :mobile,
                                **annotation('viewer', '#viewerContainer', 'PDF reader on small screens',
                                             'Read online opens the file in the full-window viewer.')) { show }
  end

  it 'captures the plain reader' do # rubocop:disable RSpec/NoExpectationExample
    capture('pdf_reader_block_plain') { show }
  end

  it 'captures the file picker on the block editor' do # rubocop:disable RSpec/NoExpectationExample
    capture(ENV.fetch('PICKER_SHOT', 'pdf_reader_block_picker'),
            **annotation('picker', '.ss-content[class*="ss-open"]', 'Choose a PDF',
                         'Pick an uploaded or imported PDF from the list.')) { visit_picker }
    capture('pdf_reader_block_picker_plain') { visit_picker }
  end
end
