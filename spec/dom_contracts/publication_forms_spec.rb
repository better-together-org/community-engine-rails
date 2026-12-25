# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Publication forms DOM contract', :as_platform_manager, type: :request do
  include ActionView::RecordIdentifier

  let(:locale) { I18n.default_locale }
  let!(:records) { build_published_issue }

  before do
    person = BetterTogether::User.find_by!(email: 'manager@example.test').person
    grant_content_publishing_agreement(person)
    make_content_manager(person, records[:publication])
  end

  def rendered(path)
    get path
    Nokogiri::HTML(response.body)
  end

  it 'labels every issue field and keys the contents rows' do
    issue, article = records.values_at(:issue, :article)
    page = rendered(better_together.edit_publication_issue_path('field-notes', 4, 2, locale:))
    form = page.at_css("form##{dom_id(issue, :form)}")

    %w[number issue_date page_count upload_id file privacy published_at].each do |field|
      expect(form.at_css("label[for='publication_issue_#{field}']")).to be_present, field
      expect(form.at_css("#publication_issue_#{field}")).to be_present, field
    end
    expect(form.css('.publication-contents-rows .publication-article-row .publication-article-remove')).not_to be_empty
    expect(form.css('.publication-article-add')).to be_one
    expect(page.css('.publication-delete')).to be_one
    expect(form.to_html).to include(article.title)
  end

  it 'offers the management links on the public pages' do
    expect(rendered(better_together.publications_path(locale:)).css('#new-publication-btn')).to be_one
    expect(rendered(better_together.publication_path('field-notes', locale:)).css('.publication-actions a').size).to eq(2)
    expect(rendered(better_together.publication_volume_path('field-notes', 4, locale:)).css('.publication-actions a').size)
      .to eq(2)
    expect(rendered(better_together.publication_issue_path('field-notes', 4, 2, locale:)).css('.publication-actions a'))
      .to be_one
  end
end
