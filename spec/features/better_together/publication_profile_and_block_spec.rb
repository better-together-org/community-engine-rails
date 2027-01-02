# frozen_string_literal: true

require 'rails_helper'

# AC-P8 (credits on a profile, issues on a page), AC-P13 (axe, desktop and 360 px).
RSpec.describe 'Publication credits and issues block', :accessibility, :as_platform_manager, :js, retry: 0 do
  let(:locale) { I18n.default_locale }
  let(:wcag) { %i[wcag2a wcag2aa wcag21a wcag21aa] }
  let!(:records) { build_published_issue }
  let(:block) { create(:content_publication_issues_block, publication: records[:publication]) }
  let(:page_record) do
    create(:better_together_page, privacy: 'public', published_at: 1.day.ago).tap do |page|
      page.page_blocks.create!(block:)
    end
  end

  after { page.current_window.resize_to(1400, 1000) }

  def expect_accessible
    expect(page).to be_axe_clean.according_to(*wcag)
    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
  end

  [['a wide screen', 1400], ['360 px', 360]].each do |screen, width|
    context "with #{screen}" do
      before { page.current_window.resize_to(width, 900) }

      it 'shows the credits on the profile (AC-P8, AC-P13)' do
        visit better_together.person_path(records[:writer], locale:)
        find('#contributions-tab').click

        expect(page).to have_css('.profile-publication-credit', text: 'Chanterelle season', wait: 10)
        expect_accessible
      end

      it 'shows the issues block on a page (AC-P13)' do
        visit "/#{locale}/#{page_record.slug}"

        expect(page).to have_css('.publication-issues-block-collection', text: 'Autumn issue')
        expect_accessible
      end
    end
  end

  it 'passes axe on the block editor (AC-P13)' do
    visit better_together.edit_content_block_path(block, locale:)

    expect(page).to have_css('.publication-issues-block-fields')
    expect_accessible
  end
end
