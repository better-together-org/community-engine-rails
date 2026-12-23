# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'People block contributor listing DOM contract', type: :request do # rubocop:disable RSpec/DescribeClass
  let(:amy) { create(:better_together_person, privacy: 'public', name: 'Amy Adams') }
  let(:zed) { create(:better_together_person, privacy: 'public', name: 'Zed Young') }
  let(:other) { create(:better_together_person, privacy: 'public', name: 'No Credit') }
  let(:issue) { create(:better_together_page, title: 'Issue one', privacy: 'public', published_at: 1.day.ago) }
  let(:index) do
    create(:better_together_page, privacy: 'public', published_at: 1.day.ago).tap do |page|
      block = BetterTogether::Content::PeopleBlock.create!(privacy: 'public', people_filter: 'contributors', people_order: 'name')
      page.page_blocks.create!(block:)
    end
  end

  before do
    configure_host_platform
    host! 'www.example.com'
    BetterTogether::Authorship.create!(author: zed, authorable: issue, role: 'editor')
    BetterTogether::Authorship.create!(author: amy, authorable: issue, role: 'author')
    other
  end

  it 'lists credited people by name' do
    get "/#{I18n.default_locale}/#{index.slug}"
    listing = Capybara.string(response.body).find('.people-block-collection')

    expect(listing.text.scan(/Amy Adams|Zed Young|No Credit/).uniq).to eq(['Amy Adams', 'Zed Young'])
  end

  it 'shows a guest an editor credit on the profile', :aggregate_failures do
    get "/#{I18n.default_locale}/p/#{zed.slug}"
    html = Capybara.string(response.body)

    expect(html).to have_css('#contributions-tab')
    expect(html.find('#contributions', visible: :all)).to have_text('Issue one')
  end
end
