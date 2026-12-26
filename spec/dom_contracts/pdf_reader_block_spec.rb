# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'PDF reader block DOM contract', type: :request do # rubocop:disable RSpec/DescribeClass
  let(:creator) { create(:better_together_user, :confirmed) }
  let(:upload) do
    create(:better_together_upload, creator: creator.person, privacy: 'public').tap do |record|
      record.file.attach(io: StringIO.new('%PDF-1.4'), filename: 'issue.pdf', content_type: 'application/pdf')
    end
  end
  let(:block) { create(:content_pdf_reader_block, upload:) }
  let(:page_record) do
    create(:better_together_page, privacy: 'public', published_at: 1.day.ago).tap do |page|
      page.page_blocks.create!(block:)
    end
  end

  before do
    configure_host_platform
    host! 'www.example.com'
    get "/#{I18n.default_locale}/#{page_record.slug}"
  end

  it 'wires the controller to its button, frame and full screen control', :aggregate_failures do
    html = Capybara.string(response.body)
    frame = "reader_content_pdf_reader_block_#{block.id}"
    root = html.find('.pdf-reader-block[data-controller="better_together--pdf-reader"]')

    expect(root).to have_css('a.pdf-reader-block__open[data-better_together--pdf-reader-target="open"]' \
                             "[aria-expanded='false'][aria-controls='#{frame}']")
    expect(root).to have_css("##{frame}[data-better_together--pdf-reader-target='frame']", visible: :all)
    expect(root).to have_css('button.pdf-reader-block__fullscreen[hidden]', visible: :all)
    expect(root).to have_css('a.pdf-reader-block__download', text: /\ADownload PDF \(.+\)\z/, normalize_ws: true)
  end
end
