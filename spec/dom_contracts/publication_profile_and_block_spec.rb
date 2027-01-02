# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Publication credits and issues block DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }
  let!(:records) { build_published_issue }
  let(:block) { create(:content_publication_issues_block, publication: records[:publication]) }
  let(:page_record) do
    create(:better_together_page, privacy: 'public', published_at: 1.day.ago).tap do |page|
      page.page_blocks.create!(block:)
    end
  end

  def document(path)
    get path
    Nokogiri::HTML5(response.body)
  end

  it 'gives each profile credit a stable id and classes', :aggregate_failures do
    html = document(better_together.person_path(records[:writer], locale:))
    entry = html.at_css("#contributions .profile-publication-credits ##{ActionView::RecordIdentifier.dom_id(records[:issue], :credit)}")

    expect(entry.at_css('.profile-issue-roles')).to be_present
    expect(entry.css('.profile-article-credits li').size).to eq(1)
  end

  it 'lists issue cards and the link to them all', :aggregate_failures do
    html = document("/#{locale}/#{page_record.slug}")

    expect(html.css('.publication-issues-block-collection .col').size).to eq(1)
    expect(html.at_css('a.publication-issues-block-all')).to be_present
  end

  it 'offers the publication and the number to show in the editor', :aggregate_failures do
    html = document(better_together.edit_content_block_path(block, locale:))
    fields = html.at_css('.publication-issues-block-fields')

    expect(fields.at_css('select[name$="[publication_id]"] option[selected]')['value']).to eq(records[:publication].id)
    expect(fields.at_css('input[name$="[item_limit]"]')['value']).to eq('4')
  end

  it 'offers the block when adding one to a page' do
    html = document(better_together.edit_page_path(page_record, locale:))

    expect(html.at_css('a[href*="PublicationIssuesBlock"]')).to be_present
  end
end
