# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Content::Block, 'translated fields down the class tree' do # rubocop:disable RSpec/DescribeMethod, RSpec/SpecFilePathFormat
  def reread(block)
    described_class.find(block.id)
  end

  it 'keeps the tab label on a block that declares its own translated fields', :aggregate_failures do
    %i[better_together_content_image content_call_to_action_block content_card_block].each do |factory|
      expect(reread(create(factory, tab_label_en: 'Overview')).tab_label).to eq('Overview'), factory.to_s
    end
  end

  it 'keeps a parent block\'s fields on its subclass', :aggregate_failures do
    card = reread(create(:content_card_block, alt_text_en: 'A mushroom', link_url_en: '/en/about'))

    expect(card.alt_text).to eq('A mushroom')
    expect(card.link_url).to eq('/en/about')
    expect(card.heading).to be_present
  end
end
