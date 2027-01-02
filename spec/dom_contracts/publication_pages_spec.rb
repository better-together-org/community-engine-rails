# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Publication pages DOM contract', type: :request do
  include ActionView::RecordIdentifier

  let(:locale) { I18n.default_locale }
  let!(:records) { build_published_issue }

  def rendered(path)
    get path
    Nokogiri::HTML(response.body)
  end

  it 'identifies each record on the list, publication and volume pages' do
    publication, volume, issue = records.values_at(:publication, :volume, :issue)

    expect(rendered(better_together.publications_path(locale:)).css("#publications ##{dom_id(publication)}")).to be_one
    page = rendered(better_together.publication_path('field-notes', locale:))
    expect(page.css("#publication-volumes ##{dom_id(volume)}")).to be_one
    expect(rendered(better_together.publication_volume_path('field-notes', 4, locale:)).css("##{dom_id(issue)}")).to be_one
  end

  it 'identifies the reader, credits and contents on the issue page' do
    issue, article = records.values_at(:issue, :article)
    page = rendered(better_together.publication_issue_path('field-notes', 4, 2, locale:))

    expect(page.css('nav .breadcrumb-item').map { |crumb| crumb.text.squish })
      .to eq(['Home', 'Publications', records[:publication].title, 'Volume 4', 'Issue 2'])
    expect(page.css('nav.publication-neighbours a.publication-all')).to be_one
    expect(page.css("##{dom_id(issue)} .pdf-reader-block a.pdf-reader-block__open[aria-controls='#{dom_id(issue, :reader)}']"))
      .to be_one
    expect(page.css("##{dom_id(issue)} .publication-issue-summary dl.publication-issue-facts + .pdf-reader-block__actions"))
      .to be_one
    expect(page.css("##{dom_id(issue)} .pdf-reader-block > ##{dom_id(issue, :reader)}")).to be_one
    expect(page.css('#publication-contributors-tab[aria-controls="publication-contributors"]')).to be_one
    expect(page.css("#publication-overview ##{dom_id(article)}")).to be_one
    expect(page.css("#publication-contributors ##{dom_id(issue, 'contributors_3')}")).to be_one
  end
end
