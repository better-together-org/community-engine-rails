# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Rich text heading anchors DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:block) do
    create(:better_together_content_rich_text, content_html: '<p><a href="#section-b">B</a></p><h2>B</h2><p>Text</p>')
  end
  let(:page_record) do
    create(:better_together_page, privacy: 'public', published_at: 1.day.ago).tap do |record|
      record.page_blocks.create!(block:, position: 0)
    end
  end

  it 'gives the heading the id the link names', :aggregate_failures do
    get better_together.render_page_path(path: page_record.slug, locale: I18n.default_locale)

    document = Nokogiri::HTML5(response.body)
    expect(document.at_css('a[href="#section-b"]')).to be_present
    expect(document.at_css('h2#section-b')).to be_present
  end
end
