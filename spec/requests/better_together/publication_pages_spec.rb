# frozen_string_literal: true

require 'rails_helper'

# AC-P1 (only what may be seen), AC-P2 (reader and page links), AC-P3 (search), AC-P10.
RSpec.describe 'Publication pages' do
  let(:locale) { I18n.default_locale }
  let!(:records) { build_published_issue }
  let(:issue) { records[:issue] }
  let(:issue_path) { better_together.publication_issue_path('field-notes', 4, 2, locale:) }

  it 'lists publications, volumes and published issues to a signed-out visitor' do
    get better_together.publications_path(locale:)
    expect(response.body).to include('Field Notes')

    get better_together.publication_path('field-notes', locale:)
    page = Nokogiri::HTML(response.body)
    expect(page.css('.publication-issue-count').text.strip).to eq('1 issue')
    expect(response.body).not_to include('Unreleased winter')

    get better_together.publication_volume_path('field-notes', 4, locale:)
    expect(response.body).to include('Autumn issue')
    expect(response.body).not_to include('Unreleased winter')
  end

  it 'shows an issue with its reader, contents, page links and credits (AC-P2, AC-P7)' do
    get issue_path

    expect(response.body).to include('pdf-reader-block', '#page=3', 'Chanterelle season', 'Ann Writer')
    expect(response.body).not_to include('publication-report')
  end

  it 'sets out the issue facts and names the file size on its download button' do
    issue.update!(issue_date: Date.new(2025, 9, 1), page_count: 30)
    BetterTogether::Authorship.create!(authorable: issue, author: records[:writer], role: 'editor')

    get issue_path

    page = Nokogiri::HTML(response.body)
    expect(page.css('.publication-issue-facts dt').map(&:text)).to eq(%w[Published Editor PDF])
    expect(page.css('.publication-issue-facts dd').map { |dd| dd.text.squish })
      .to include('September 2025', 'Ann Writer', a_string_starting_with('30 pages, '))
    expect(page.css('.pdf-reader-block__download').text).to include('Download PDF (')
  end

  it 'lists each issue of a volume with its month, editor, length, contents and file' do
    issue.update!(issue_date: Date.new(2025, 9, 1), page_count: 30)
    BetterTogether::Authorship.create!(authorable: issue, author: records[:writer], role: 'editor')

    get better_together.publication_volume_path('field-notes', 4, locale:)

    page = Nokogiri::HTML(response.body)
    expect(page.css('.publication-issue-meta').text).to include('September 2025', 'Edited by Ann Writer', '30 pages')
    expect(page.css('.publication-issue-contents').text).to include('Chanterelle season, by Ann Writer')
    expect(page.css('.publication-download').first['href']).to start_with("/f/#{issue.upload_id}/download")
    expect(page.css('a.publication-all').first['href']).to eq(better_together.publication_path('field-notes', locale:))
  end

  it 'names nobody and offers no private file on a volume when both are hidden' do
    records[:publication].community.update!(contributors_display_visibility: 'off')
    BetterTogether::Upload.where(id: issue.upload_id).update_all(privacy: 'private')

    get better_together.publication_volume_path('field-notes', 4, locale:)

    expect(response.body).to include('Chanterelle season')
    expect(response.body).not_to include('Ann Writer', 'publication-download')
  end

  it 'links to the issues either side across volumes, never to a draft' do
    later = create(:better_together_publication_volume, publication: records[:publication], number: 5, year: 2026)
    create(:better_together_publication_issue, volume: later, number: 1, title: 'Spring issue')

    get issue_path

    page = Nokogiri::HTML(response.body)
    expect(page.css('a.publication-next').text).to include('Spring issue')
    expect(page.css('a.publication-previous')).to be_empty
    expect(page.css('.social-share-buttons')).to be_one
  end

  it 'offers no reader for a file the visitor may not download' do
    BetterTogether::Upload.where(id: issue.upload_id).update_all(privacy: 'private')

    get issue_path

    expect(response).to have_http_status(:ok)
    page = Nokogiri::HTML(response.body)
    expect(page.css('.pdf-reader-block')).to be_empty
    expect(page.css('a[data-pdf-reader]')).to be_empty
  end

  it 'names no contributor when the community has turned that off' do
    records[:publication].community.update!(contributors_display_visibility: 'off')

    get issue_path

    expect(response.body).to include('Chanterelle season')
    expect(response.body).not_to include('Ann Writer')
  end

  it 'offers no reader for a file that is not a PDF' do
    issue.upload.file.blob.update!(content_type: 'text/plain')

    get issue_path

    expect(Nokogiri::HTML(response.body).css('.pdf-reader-block, a[data-pdf-reader]')).to be_empty
  end

  it 'stops serving a cover to strangers once the issue is a draft' do
    png = Base64.decode64('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==')
    issue.cover_image.attach(io: StringIO.new(png), filename: 'cover.png', content_type: 'image/png')
    cover = Rails.application.routes.url_helpers.rails_blob_path(issue.cover_image, only_path: true)

    get cover
    expect(response).not_to have_http_status(:unauthorized)

    issue.update!(published_at: nil)
    get cover
    expect(response).to have_http_status(:unauthorized)
  end

  it 'refreshes the sitemap when an issue is unpublished' do
    BetterTogether::SitemapRefreshable.enabled = true
    allow(BetterTogether::SitemapRefreshJob).to receive(:enqueue_unless_pending)

    issue.update!(published_at: nil)

    expect(BetterTogether::SitemapRefreshJob).to have_received(:enqueue_unless_pending).with(issue.platform_id)
  ensure
    BetterTogether::SitemapRefreshable.enabled = nil
  end

  it 'does not find drafts, private publications or another platform (AC-P10)' do
    get better_together.publication_issue_path('field-notes', 4, 3, locale:)
    expect(response).to have_http_status(:not_found)

    records[:publication].update!(privacy: 'private')
    get issue_path
    expect(response).to have_http_status(:not_found)
    get better_together.publications_path(locale:)
    expect(response.body).not_to include('Field Notes')

    elsewhere = create(:better_together_platform)
    create(:better_together_publication, identifier: 'elsewhere', platform: nil,
                                         community: create(:better_together_community, platform: elsewhere))
    get better_together.publication_path('elsewhere', locale:)
    expect(response).to have_http_status(:not_found)
  end

  it 'finds an article by its title and links to its page (AC-P3)' do
    get better_together.search_path(locale:, q: 'Chanterelle')

    expect(response.body).to include('Chanterelle season', "#{issue_path}#page-3")
  end

  it 'leaves a draft out of search' do
    get better_together.search_path(locale:, q: 'Unreleased')

    expect(response.body).not_to include(better_together.publication_issue_path('field-notes', 4, 3, locale:))
  end

  it 'does not name a hidden issue on the report form' do
    user = create(:better_together_user, :confirmed)
    login(user.email, user.password)
    draft = records[:volume].issues.find_by!(number: 3)

    get better_together.new_report_path(locale:, reportable_type: draft.class.name, reportable_id: draft.id)

    expect(response.body).not_to include('Unreleased winter')
  end

  it 'puts public publications and issues in the sitemap' do
    host = BetterTogether::Platform.find_by(host: true)
    paths = []
    sitemap = double
    allow(sitemap).to receive(:add) { |path, **| paths << path }

    BetterTogether::SitemapHelper.add_publications(sitemap, locale, platform: host)

    expect(paths).to include(issue_path, better_together.publication_path('field-notes', locale:))
    expect(paths.join).not_to include('/issues/3')
  end
end
