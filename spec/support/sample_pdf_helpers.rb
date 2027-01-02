# frozen_string_literal: true

# A small real PDF, so the in-page viewer has pages to draw with its own vendored fonts.
module SamplePdfHelpers
  # Three pages, each with one line of text in a standard font.
  def sample_pdf(title = 'Spring newsletter')
    words = %w[one two three]
    kids = words.each_index.map { |index| "#{3 + (index * 2)} 0 R" }.join(' ')
    objects = ['<</Type/Catalog/Pages 2 0 R>>', "<</Type/Pages/Kids[#{kids}]/Count #{words.size}>>"]
    words.each_with_index { |word, index| objects.concat(pdf_page(4 + (index * 2), "#{title}, page #{word}")) }
    assemble_pdf(objects)
  end

  private

  def pdf_page(content_number, text)
    stream = "BT /F1 36 Tf 60 700 Td (#{text}) Tj ET"
    ["<</Type/Page/Parent 2 0 R/MediaBox[0 0 612 792]/Contents #{content_number} 0 R" \
     '/Resources<</Font<</F1<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>>>>>>>',
     "<</Length #{stream.bytesize}>>\nstream\n#{stream}\nendstream"]
  end

  def assemble_pdf(objects)
    pdf = +"%PDF-1.4\n"
    offsets = write_objects(pdf, objects)
    xref = pdf.bytesize
    pdf << "xref\n0 #{objects.size + 1}\n0000000000 65535 f \n"
    offsets.each { |offset| pdf << format("%010d 00000 n \n", offset) }
    pdf << "trailer\n<</Size #{objects.size + 1}/Root 1 0 R>>\nstartxref\n#{xref}\n%%EOF"
  end

  # Returns the byte position of each object, which the cross-reference table needs.
  def write_objects(pdf, objects)
    objects.each_with_index.map do |object, index|
      pdf.bytesize.tap { pdf << "#{index + 1} 0 obj\n#{object}\nendobj\n" }
    end
  end
end

RSpec.configure { |config| config.include SamplePdfHelpers }
