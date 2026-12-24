# frozen_string_literal: true

require 'rails_helper'

# As a content editor, I group page blocks into tabs so a long page stays easy to scan.
#   T1 neighbouring labelled blocks show as tabs, sharing a tab when they share a label
#   T2 a single label, or no label, renders the blocks as usual
#   T3 an editor can set and change the label on the block form
RSpec.describe 'Page block tabs', :as_platform_manager do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }
  let(:page_record) do
    create(:better_together_page, privacy: 'public', published_at: 1.day.ago).tap do |record|
      blocks.each_with_index { |block, position| record.page_blocks.create!(block:, position:) }
    end
  end

  def block(text, tab_label = nil)
    create(:better_together_content_rich_text, content_html: "<p>#{text}</p>", tab_label_en: tab_label)
  end

  def rendered
    get better_together.render_page_path(path: page_record.slug, locale:)
    Capybara.string(response.body)
  end

  context 'with two labels' do
    let(:blocks) do
      [block('Before'), block('In this issue', 'Overview'), block('People', 'Contributors'), block('More', 'Overview')]
    end

    it 'T1 shows one tab per label and puts blocks with the same label together', :aggregate_failures do
      html = rendered

      expect(html.all('[role="tablist"] [role="tab"]').map(&:text)).to eq(%w[Overview Contributors])
      expect(html).to have_css('[role="tab"][aria-selected="true"]', count: 1, text: 'Overview')
      panels = html.all('[role="tabpanel"]', visible: :all)
      expect(panels.map { |panel| panel.all('.content-block', visible: :all).size }).to eq([2, 1])
      expect(html).to have_css('.content-block', text: 'Before')
      expect(html).to have_no_css('[role="tabpanel"] .content-block', text: 'Before', visible: :all)
    end
  end

  context 'with a partly translated page' do
    let(:blocks) do
      [block('In this issue', 'Overview'), block('People', 'Contributors'), block('More', 'Overview')].tap do |all|
        all.first.update!(tab_label_fr: 'Aperçu')
      end
    end
    let(:locale) { :fr }

    it 'T2 keeps the same tabs in every language', :aggregate_failures do
      expect(rendered.all('[role="tab"]').map(&:text)).to eq(%w[Aperçu Contributors])
    end
  end

  context 'with one label or none' do
    let(:blocks) { [block('First', 'Overview'), block('Second', 'Overview'), block('Third')] }

    it 'T2 renders the blocks as usual', :aggregate_failures do
      html = rendered

      expect(html).to have_no_css('[role="tablist"]')
      expect(html).to have_css('.content-block', count: 3)
    end
  end

  context 'when editing a block' do
    let(:blocks) { [block('People')] }

    it 'T3 offers the field and saves it', :aggregate_failures do
      record = page_record.blocks.first
      get better_together.edit_content_block_path(record, locale:)
      expect(Capybara.string(response.body)).to have_css('.block-tab-label-field input[name$="[tab_label_en]"]',
                                                         visible: :all)

      patch better_together.content_block_path(record, locale:), params: { block: { tab_label_en: 'Contributors' } }

      expect(record.class.find(record.id).tab_label_en).to eq('Contributors')
    end
  end
end
