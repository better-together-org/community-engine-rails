# frozen_string_literal: true

module BetterTogether
  # The address of the PDF viewer for an upload, and whether the viewer can show it.
  module PdfReaderHelper
    def pdf_viewer_path(upload, page: nil)
      viewer = "#{BetterTogether::PdfjsAssets::VIEWER_PATH}?#{{ file: better_together.short_file_path(upload) }.to_query}"
      page.present? ? "#{viewer}#page=#{page.to_i}" : viewer
    end

    # For the element that wraps the reader's buttons and its frame, wherever each one sits.
    def pdf_reader_attributes(label)
      prefix = 'data-better_together--pdf-reader'
      { 'data-controller' => 'better_together--pdf-reader',
        "#{prefix}-title-value" => t('better_together.content.blocks.pdf_reader_block.frame_title', name: label),
        "#{prefix}-close-label-value" => t('better_together.content.blocks.pdf_reader_block.close') }
    end

    # A file that is attached, a PDF, released by content scanning and open to this visitor.
    def readable_pdf?(upload)
      upload.present? && upload.attached? && upload.file.content_type == 'application/pdf' &&
        upload.content_security_releasable? && policy(upload).download?
    end
  end
end
