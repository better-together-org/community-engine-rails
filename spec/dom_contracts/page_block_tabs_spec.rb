# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Page block tabs DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:blocks) do
    %w[Overview Contributors].map do |label|
      create(:better_together_content_rich_text, content_html: "<p>#{label}</p>", tab_label_en: label)
    end
  end
  let(:page_record) do
    create(:better_together_page, privacy: 'public', published_at: 1.day.ago).tap do |record|
      blocks.each_with_index { |block, position| record.page_blocks.create!(block:, position:) }
    end
  end

  it 'ties each tab to its panel', :aggregate_failures do
    get better_together.render_page_path(path: page_record.slug, locale: I18n.default_locale)
    group = Nokogiri::HTML5(response.body).at_css("#block-tabs-#{blocks.first.id}.page-block-tabs")

    expect(group.at_css('.page-block-tabs__list[role="tablist"]')['aria-label']).to be_present
    group.css('[role="tab"]').each do |tab|
      panel = group.at_css("##{tab['aria-controls']}[role='tabpanel']")
      expect(panel['aria-labelledby']).to eq(tab['id'])
    end
    expect(group.css('[role="tabpanel"]').size).to eq(2)
  end

  it 'offers the label field for blocks that show something, and not for a style block', :aggregate_failures do
    get better_together.edit_content_block_path(blocks.first, locale: I18n.default_locale)
    expect(response.body).to include('block-tab-label-field')

    css = BetterTogether::Content::Css.create!(content_en: '.x { color: red; }')
    get better_together.edit_content_block_path(css, locale: I18n.default_locale)
    expect(response.body).not_to include('block-tab-label-field')
  end
end
