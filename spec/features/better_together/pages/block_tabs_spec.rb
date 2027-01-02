# frozen_string_literal: true

require 'rails_helper'

# T4 a reader moves between tabs with the mouse or the keyboard, and the whole page passes axe.
RSpec.describe 'Page block tabs in the browser', :accessibility, :js, :no_auth, retry: 0 do
  let(:page_record) do
    create(:better_together_page, title: 'Spring issue', privacy: 'public', published_at: 1.day.ago).tap do |record|
      { 'Overview' => 'What is in this issue.', 'Contributors' => 'Who made it.' }.each_with_index do |(label, text), i|
        record.page_blocks.create!(position: i, block: create(:better_together_content_rich_text,
                                                              content_html: "<p>#{text}</p>", tab_label_en: label))
      end
    end
  end

  [[1280, 900], [390, 844]].each do |width, height|
    it "T4 switches tabs from the keyboard and passes axe at #{width}px" do
      page.current_window.resize_to(width, height)
      visit better_together.render_page_path(path: page_record.slug, locale: I18n.default_locale)
      expect(page).to have_css('[role="tabpanel"]', text: 'What is in this issue.')
      expect(page).to have_no_text('Who made it.')

      find('[role="tab"]', text: 'Overview').click
      find('[role="tab"][aria-selected="true"]').send_keys(:right)

      expect(page).to have_css('[role="tab"][aria-selected="true"]', text: 'Contributors')
      expect(page).to have_css('[role="tabpanel"]', text: 'Who made it.')
      expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
    end
  end
end
