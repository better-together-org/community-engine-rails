# frozen_string_literal: true

require 'rails_helper'

# A reader sees names with apostrophes and ampersands as written, in the browser tab and in shared links.
RSpec.describe 'Title and description escaping', :no_auth do # rubocop:disable RSpec/DescribeClass
  let(:title) { %(O'Brien & "Friends") }
  let(:page_record) do
    create(:better_together_page, title:, meta_description: "#{title} walk the shore.", privacy: 'public',
                                  published_at: 1.day.ago)
  end

  it 'escapes the title and description once', :aggregate_failures do
    get better_together.render_page_path(path: page_record.slug, locale: I18n.default_locale)
    html = Nokogiri::HTML5(response.body)

    expect(html.at_css('title').text.squish).to start_with(title)
    expect(html.at_css('meta[name="description"]')['content']).to eq("#{title} walk the shore.")
    expect(html.at_css('meta[property="og:title"]')['content']).to include(title)
    expect(response.body).not_to include('&amp;#39;', '&amp;amp;', '&amp;quot;')
  end

  it 'still escapes markup typed into a title' do
    page_record.update!(title: '<script>alert(1)</script>')
    get better_together.render_page_path(path: page_record.slug, locale: I18n.default_locale)

    expect(response.body).not_to include('<script>alert(1)</script>')
  end
end
