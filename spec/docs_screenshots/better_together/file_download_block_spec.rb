# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec \
#     spec/docs_screenshots/better_together/file_download_block_spec.rb'
RSpec.describe 'Documentation screenshots for the file download block', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let(:host_platform) do
    configure_host_platform.tap { |platform| platform.update!(privacy: 'public', host_url: 'http://www.example.com') }
  end
  let(:upload) do
    create(:better_together_upload, privacy: 'public', platform: host_platform).tap do |record|
      record.file.attach(io: StringIO.new(valid_pdf), filename: 'board-minutes-march.pdf',
                         content_type: 'application/pdf')
    end
  end
  let(:block) do
    create(:content_file_download_block, upload_id: upload.id, label_en: 'Board minutes, March',
                                         description_en: 'Approved at the March board meeting.')
  end
  let(:docs_page) do
    create(:better_together_page, title: 'Board documents', slug: 'board-documents', privacy: 'public',
                                  published_at: 1.day.ago, platform: host_platform, show_title: true).tap do |record|
      record.page_blocks.create!(block:, position: 0)
    end
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    docs_page
  end

  after { Current.platform = nil }

  # A one page PDF with a correct cross reference table, so Active Storage can draw its first page.
  def valid_pdf # rubocop:disable Metrics/AbcSize
    content = 'BT /F1 28 Tf 40 340 Td (Board minutes) Tj ET'
    objects = ['<</Type/Catalog/Pages 2 0 R>>', '<</Type/Pages/Kids[3 0 R]/Count 1>>',
               '<</Type/Page/Parent 2 0 R/MediaBox[0 0 300 400]/Contents 4 0 R/Resources<</Font<</F1 5 0 R>>>>>>',
               "<</Length #{content.bytesize}>>\nstream\n#{content}\nendstream",
               '<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>']
    body = +"%PDF-1.4\n"
    offsets = objects.each_with_index.map do |obj, i|
      body.bytesize.tap { body << "#{i + 1} 0 obj\n#{obj}\nendobj\n" }
    end
    xref = body.bytesize
    body << "xref\n0 #{objects.size + 1}\n0000000000 65535 f \n"
    offsets.each { |o| body << format("%010d 00000 n \n", o) }
    body << "trailer\n<</Root 1 0 R/Size #{objects.size + 1}>>\nstartxref\n#{xref}\n%%EOF\n"
  end

  def metadata(flow)
    { locale:, role: 'visitor', feature_set: 'file_download_block', flow:,
      source_spec: self.class.metadata[:file_path] }
  end

  def visit_picker
    capybara_login_as_platform_manager
    visit better_together.edit_content_block_path(block, locale:)
    expect(page).to have_css('.file-download-block-fields .ss-main, .file-download-block-fields select', visible: :all)
    scroll_to(find('.file-download-block-fields'), align: :top)
    sleep 1
  end

  def visit_block
    visit better_together.render_page_path(path: 'board-documents', locale:)
    expect(page).to have_css('.file-download-block')
    page.execute_script("document.querySelector('.file-download-block').scrollIntoView({block: 'center'})")
    page.execute_script("document.querySelectorAll('img[loading=lazy]').forEach(i => { i.loading = 'eager' })")
    sleep 1
  end

  it 'captures the annotated block' do # rubocop:disable RSpec/NoExpectationExample
    bullets = ['The link text is the block label, else the file name.',
               'Type and size come from the upload.']
    BetterTogether::CapybaraScreenshotEngine.capture(
      'file_download_block', device: :both, metadata: metadata('annotated'),
                             callouts: [{ id: 'card', selector: '.file-download-block', title: 'Download card',
                                          bullets: }],
                             narrative: { title: 'File download block', audience: %w[visitor editor],
                                          journey_step: 'As a visitor, I download a document from a page.',
                                          callouts: [{ id: 'card', title: 'Download card',
                                                       description: bullets.join(' ') }],
                                          accessibility_notes: 'The title is a real link; the icon is hidden from AT.' }
    ) { visit_block }
  end

  it 'captures the plain block' do # rubocop:disable RSpec/NoExpectationExample
    BetterTogether::CapybaraScreenshotEngine.capture(
      'file_download_block_plain', device: :both, metadata: metadata('plain')
    ) { visit_block }
  end

  it 'captures the card with a first page preview' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'file_download_block_preview', device: :both, metadata: metadata('preview'),
                                     callouts: [{ id: 'preview', selector: '.file-download-block__preview',
                                                  title: 'First page preview',
                                                  bullets: ['Drawn from the first page of the PDF, or an uploaded cover.'] }],
                                     narrative: { title: 'File download block with preview', audience: %w[visitor editor],
                                                  journey_step: 'As a visitor, I see what the document looks like.',
                                                  callouts: [{ id: 'preview', title: 'First page preview',
                                                               description: 'Shown instead of the file icon.' }],
                                                  accessibility_notes: 'Decorative image with empty alt text; the title is the link.' }
    ) do
      visit_block
      expect(page).to have_css('img.file-download-block__preview')
    end
  end

  it 'captures the plain card with a first page preview' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'file_download_block_preview_plain', device: :both, metadata: metadata('preview_plain')
    ) do
      visit_block
      expect(page).to have_css('img.file-download-block__preview')
    end
  end

  it 'captures the file picker on the block editor' do # rubocop:disable RSpec/NoExpectationExample
    BetterTogether::CapybaraScreenshotEngine.capture(
      'file_download_block_picker', device: :both, metadata: metadata('picker').merge(role: 'platform_manager'),
                                    callouts: [{ id: 'picker', selector: '.file-download-block-upload-field',
                                                 title: 'File picker',
                                                 bullets: ['Your own files, and the platform public files for its managers.'] }],
                                    narrative: { title: 'Choosing a file for a download block', audience: %w[content_editor],
                                                 journey_step: 'As a steward, I swap the document a page offers.',
                                                 callouts: [{ id: 'picker', title: 'File picker',
                                                              description: 'The placed file stays selected.' }],
                                                 accessibility_notes: 'The list has a visible label.' }
    ) { visit_picker }
  end

  it 'captures the unannotated file picker' do # rubocop:disable RSpec/NoExpectationExample
    BetterTogether::CapybaraScreenshotEngine.capture(
      'file_download_block_picker_plain', device: :both,
                                          metadata: metadata('picker_plain').merge(role: 'platform_manager')
    ) { visit_picker }
  end
end
