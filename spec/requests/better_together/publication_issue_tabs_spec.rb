# frozen_string_literal: true

require 'rails_helper'

# Overview and contributors on an issue page, with page pictures.
RSpec.describe 'Publication issue tabs' do
  let(:locale) { I18n.default_locale }
  let!(:records) { build_published_issue }
  let(:issue) { records[:issue] }
  let(:writer) { records[:writer] }
  let(:issue_path) { better_together.publication_issue_path('field-notes', 4, 2, locale:) }
  let(:send_pictures) do
    lambda do |*files, **more|
      patch issue_path, params: { publication_issue: { number: 2, page_images: files, **more } }
    end
  end

  let(:page_html) do
    get issue_path
    Nokogiri::HTML(response.body)
  end

  def picture(name) = Rack::Test::UploadedFile.new(picture_path, 'image/png', original_filename: name)
  def picture_path = BetterTogether::Engine.root.join('spec/fixtures/files/publication_cover.png')

  def group_texts
    page_html.css('.publication-contributor-group').map { |group| group.text.squish }
  end

  before do
    create(:better_together_publication_issue_page, issue:, number: 3)
  end

  it 'lists contents on one line each and contributors by page' do
    BetterTogether::Authorship.create!(authorable: issue, author: writer, role: 'editor')
    BetterTogether::Authorship.create!(authorable: issue, author: writer, role: 'photographer',
                                       details: { 'pages' => '5-6' })

    expect(page_html.css('.publication-contents').text.squish).to include('Chanterelle season, by Ann Writer')
    expect(page_html.css('.publication-contributor-count').text.strip).to eq('1')
    expect(group_texts.map { |text| text.split.first(2).join(' ') })
      .to eq(['Whole issue', 'Page 3', 'Page 5', 'Page 6', 'Page not'])
    expect(group_texts[1]).to include('Ann Writer: Chanterelle season')
    expect(page_html.css('.publication-contributor-group img.publication-page-thumb').size).to eq(1)
  end

  it 'shows no contributors tab when the record hides its contributors' do
    records[:publication].community.update!(contributors_display_visibility: 'off')

    expect(page_html.css('#publication-contributors-tab')).to be_empty
    expect(page_html.text).not_to include('Ann Writer')
  end

  it 'serves a page picture only while the viewer may read the issue file' do
    source = page_html.at_css('img.publication-page-thumb')['src']

    get source
    follow_redirect! while response.redirect?
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to start_with('image/')

    BetterTogether::Upload.where(id: issue.upload_id).update_all(privacy: 'private')
    get source
    expect(response.status).to be_in([401, 403, 404])
  end

  it 'shows no page pictures when the file is restricted' do
    BetterTogether::Upload.where(id: issue.upload_id).update_all(privacy: 'private')

    expect(page_html.css('img.publication-page-thumb')).to be_empty
  end

  it 'leaves a restricted file\'s pages out of lists and exports' do
    scope = -> { BetterTogether::PublicationIssuePagePolicy::Scope.new(nil, BetterTogether::PublicationIssuePage.all).resolve }
    expect(scope.call.map(&:number)).to eq([3])

    BetterTogether::Upload.where(id: issue.upload_id).update_all(privacy: 'private')
    expect(scope.call).to be_empty
  end

  it 'lists an article credit under its own pages' do
    BetterTogether::Authorship.create!(authorable: records[:article], author: writer, role: 'photographer',
                                       details: { 'pages' => '8, 112-15' })

    expect(group_texts.map { |text| text.split.first(2).join(' ') }).to include('Page 8', 'Page 112')
  end

  it 'opens on contributors when an issue has credits and no contents' do
    records[:article].destroy!

    expect(page_html.css('#publication-overview-tab')).to be_empty
    expect(page_html.css('#publication-contributors.active')).to be_one
  end

  describe 'sending page pictures with the issue form' do
    let(:manager) { create(:better_together_user, :confirmed) }

    before do
      make_content_manager(manager.person, records[:publication])
      sign_in manager
    end

    it 'files each picture under the page number that ends its name, replacing the old one' do
      send_pictures.call(picture('page-3.png'), picture('page-12.png'))

      expect(response).to have_http_status(:see_other)
      expect(issue.pages.reload.map(&:number)).to eq([3, 12])
    end

    it 'saves nothing when a file name has no page number' do
      send_pictures.call(picture('cover.png'), title: 'Changed')

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include('cover.png')
      expect(issue.reload.title).to eq('Autumn issue')
    end

    it 'refuses two files for one page' do
      send_pictures.call(picture('page-3.png'), picture('ad-3.png'))

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include('ad-3.png')
    end

    it 'removes the pictures on request' do
      send_pictures.call(remove_page_images: '1')

      expect(issue.pages.reload).to be_empty
    end
  end
end
