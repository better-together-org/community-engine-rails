# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Card block DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:cards) do
    [create(:content_card_block, heading_en: 'First', placement: 'start'), create(:content_card_block, heading_en: 'Second')]
  end
  let(:page_record) do
    create(:better_together_page, privacy: 'public', published_at: 1.day.ago).tap do |record|
      cards.each_with_index { |block, position| record.page_blocks.create!(block:, position:) }
    end
  end

  def rendered
    get better_together.render_page_path(path: page_record.slug, locale: I18n.default_locale)
    Nokogiri::HTML5(response.body)
  end

  it 'shows neighbouring cards as one grid', :aggregate_failures do
    grid = rendered.at_css("#card-grid-#{cards.first.id}.page-card-grid")

    expect(grid.css('.page-card-grid__cell .bt-card').size).to eq(2)
    expect(grid.css('.bt-card__heading').map(&:text)).to eq(%w[First Second])
    expect(grid.at_css('.bt-card')['class']).to include('bt-card--start')
    expect(grid.at_css('.bt-card__link')['href']).to eq('/en/about')
  end

  it 'leaves a lone card out of a grid', :aggregate_failures do
    cards.pop
    document = rendered

    expect(document.at_css('.bt-card')).to be_present
    expect(document.at_css('.page-card-grid')).to be_nil
  end

  it 'marks an image set beside the text, and only then', :aggregate_failures do
    image = create(:content_card_block).becomes(BetterTogether::Content::Image)

    expect(image.tap { |block| block.placement = 'end' }.inline_classes).to include('bt-picture-beside--end')
    expect(image.tap { |block| block.placement = 'full' }.inline_classes).not_to include('bt-picture-beside')
  end

  it 'refuses an unknown placement' do
    expect(build(:content_card_block, placement: 'middle')).not_to be_valid
  end

  it 'offers the card fields in the block form', :aggregate_failures do
    get better_together.edit_content_block_path(cards.first, locale: I18n.default_locale)

    expect(response.body).to include('card-block-fields', 'image-placement-field')
  end
end
