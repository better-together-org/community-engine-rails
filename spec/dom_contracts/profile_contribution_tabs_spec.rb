# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Profile contribution tabs DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }
  let!(:records) { build_published_issue }

  def contributions
    get better_together.person_path(records[:writer], locale:)
    Nokogiri::HTML5(response.body).at_css('#contributions')
  end

  it 'shows one kind of contribution without tabs', :aggregate_failures do
    pane = contributions

    expect(pane.at_css('.profile-publication-credits')).to be_present
    expect(pane.at_css('.profile-contribution-tabs')).to be_nil
  end

  it 'puts two kinds in tabs that name their counts', :aggregate_failures do
    post_record = create(:better_together_post, privacy: 'public', published_at: 1.day.ago)
    BetterTogether::Authorship.create!(authorable: post_record, author: records[:writer], role: 'editor')

    pane = contributions
    tabs = pane.css('.profile-contribution-tabs [role="tab"]')

    expect(tabs.map { |tab| tab.text.strip }).to eq(['Publications (1)', 'Posts (1)'])
    tabs.each { |tab| expect(pane.at_css("##{tab['aria-controls']}")['aria-labelledby']).to eq(tab['id']) }
    expect(pane.css('.tab-pane.active').size).to eq(1)
  end
end
