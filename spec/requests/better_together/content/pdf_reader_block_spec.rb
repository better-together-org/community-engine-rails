# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'PDF reader block' do
  let(:creator) { create(:better_together_user, :confirmed) }
  let(:privacy) { 'public' }
  let(:upload) do
    create(:better_together_upload, creator: creator.person, privacy:).tap do |record|
      record.file.attach(io: StringIO.new('%PDF-1.4 sample'), filename: 'issue.pdf', content_type: 'application/pdf')
    end
  end
  let(:block) { create(:content_pdf_reader_block, upload:, start_page: '3') }
  let(:page_record) do
    create(:better_together_page, privacy: 'public', published_at: 1.day.ago).tap do |page|
      page.page_blocks.create!(block:)
    end
  end

  before do
    configure_host_platform
    host! 'www.example.com'
  end

  describe 'on a page' do
    subject(:html) do
      get "/#{I18n.default_locale}/#{page_record.slug}"
      Capybara.string(response.body)
    end

    it 'links to the viewer at the start page, and to the download', :aggregate_failures do
      href = html.find('a.pdf-reader-block__open')[:href]

      expect(href).to start_with(BetterTogether::PdfjsAssets::VIEWER_PATH)
      expect(href).to include(CGI.escape("/f/#{upload.id}")).and end_with('#page=3')
      expect(html).to have_css("a.pdf-reader-block__download[href^='/f/#{upload.id}/download']")
    end

    context 'when the malware scan holds the file' do
      before { allow(BetterTogether::ContentSecurity::BlobAccessPolicy).to receive(:download_allowed_for_record?).and_return(false) }

      it 'offers no link to it', :aggregate_failures do
        expect(html).to have_css('.pdf-reader-block__empty')
        expect(html).to have_no_css('a.pdf-reader-block__open, a.pdf-reader-block__download')
      end
    end

    context 'when the file is private' do
      let(:privacy) { 'private' }

      it 'shows a guest no link to it', :aggregate_failures do
        expect(html).to have_css('.pdf-reader-block__empty')
        expect(html).to have_no_css('a.pdf-reader-block__open')
      end
    end
  end

  it 'does not reach a file that belongs to another platform' do
    other = create(:better_together_platform, :public)
    BetterTogether::Upload.where(id: upload.id).update_all(platform_id: other.id)

    expect(create(:content_pdf_reader_block, upload:).upload).to be_nil
  end

  it 'refuses a file that is not a PDF', :aggregate_failures do
    text = create(:better_together_upload, creator: creator.person)
    text.file.attach(io: StringIO.new('notes'), filename: 'notes.txt', content_type: 'text/plain')

    record = build(:content_pdf_reader_block, upload: text)

    expect(record).not_to be_valid
    expect(record.errors[:upload_id]).to include('is not a PDF')
  end

  describe 'viewer files' do
    it 'serves the viewer with its own content security policy', :aggregate_failures do
      get BetterTogether::PdfjsAssets::VIEWER_PATH

      expect(response).to have_http_status(:ok)
      expect(response.headers['Content-Security-Policy']).to include("'wasm-unsafe-eval'", "frame-ancestors 'self'")
      expect(response.headers['Cache-Control']).to include('immutable')
    end

    it 'serves modules as JavaScript' do
      get "#{BetterTogether::PdfjsAssets::PREFIX}/build/pdf.worker.mjs"

      expect(response.media_type).to eq('text/javascript')
    end

    it 'serves nothing outside the viewer folder' do
      middleware = BetterTogether::PdfjsAssets.new(->(_env) { [404, {}, []] })

      status, = middleware.call(Rack::MockRequest.env_for("#{BetterTogether::PdfjsAssets::PREFIX}/%2e%2e/%2e%2e/engine.rb"))

      expect(status).to eq(404)
    end
  end
end
