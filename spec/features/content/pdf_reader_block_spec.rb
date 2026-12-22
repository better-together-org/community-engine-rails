# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Reading a PDF on a page', :js do
  let(:creator) { create(:better_together_user, :confirmed) }
  let(:upload) do
    create(:better_together_upload, creator: creator.person, privacy: 'public').tap do |record|
      record.file.attach(io: StringIO.new(two_page_pdf), filename: 'issue.pdf', content_type: 'application/pdf')
    end
  end
  let(:page_record) do
    create(:better_together_page, privacy: 'public', published_at: 1.day.ago).tap do |page|
      page.page_blocks.create!(block: create(:content_pdf_reader_block, upload:))
    end
  end

  # Smallest PDF with two pages that PDF.js opens without repairing it.
  def two_page_pdf
    objects = ['<</Type/Catalog/Pages 2 0 R>>', '<</Type/Pages/Kids[3 0 R 4 0 R]/Count 2>>',
               '<</Type/Page/Parent 2 0 R/MediaBox[0 0 300 400]>>', '<</Type/Page/Parent 2 0 R/MediaBox[0 0 300 400]>>']
    pdf = +"%PDF-1.4\n"
    offsets = objects.each_with_index.map do |object, index|
      pdf.bytesize.tap { pdf << "#{index + 1} 0 obj\n#{object}\nendobj\n" }
    end
    xref = pdf.bytesize
    pdf << "xref\n0 5\n0000000000 65535 f \n" << offsets.map { |offset| format("%010d 00000 n \n", offset) }.join
    pdf << "trailer\n<</Size 5/Root 1 0 R>>\nstartxref\n#{xref}\n%%EOF"
  end

  before { upload.file_content_security_downloadable? }

  it 'opens the viewer under the button, shows the pages and closes again', :aggregate_failures do
    visit "/#{I18n.default_locale}/#{page_record.slug}"
    expect(page).to have_css('.pdf-reader-block[data-ready]', wait: 10)
    click_link 'Read online'

    expect(page).to have_css('iframe[title="Spring issue, PDF reader"]')
    within_frame(find('.pdf-reader-block__frame iframe')) do
      expect(page).to have_css('#numPages', text: '2', wait: 20)
    end

    click_link 'Close reader'
    expect(page).to have_no_css('.pdf-reader-block__frame iframe', visible: :visible)
  end
end
