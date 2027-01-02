# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c "RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/card_block_spec.rb"
RSpec.describe 'Documentation screenshots for the card block', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let!(:host_platform) { configure_host_platform.tap { |platform| platform.update!(privacy: 'public') } }
  let(:page_record) do
    create(:better_together_page, title: 'Annual reports', privacy: 'public', published_at: 1.day.ago).tap do |record|
      %w[2007 2006 2005 2004].each_with_index do |year, position|
        block = create(:content_card_block, heading_en: year, body_text_en: 'The report for this year.',
                                            link_label_en: "Read the #{year} report", placement: 'start')
        record.page_blocks.create!(block:, position:)
      end
    end
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after { Current.platform = nil }

  # Pictures that load late move the page under the outline, so wait for them.
  def wait_for_pictures(scope)
    page.evaluate_async_script(<<~JS, "#{scope} img")
      const done = arguments[arguments.length - 1];
      const images = Array.from(document.querySelectorAll(arguments[0]));
      images.forEach((image) => { image.loading = 'eager'; });
      Promise.all(images.map((image) => image.decode().catch(() => null))).then(() => done(true));
    JS
    loaded = "Array.from(document.querySelectorAll('#{scope} img')).every((i) => i.complete && i.naturalWidth > 0)"
    expect(page.evaluate_script(loaded)).to be(true)
  end

  def open_page
    visit better_together.render_page_path(path: page_record.slug, locale: I18n.default_locale)
    expect(page).to have_css('.page-card-grid .bt-card', count: 4)
    expect(page).to have_css('.bt-card__picture')
    wait_for_pictures('.page-card-grid')
    page.execute_script("document.querySelector('.page-card-grid').scrollIntoView({block: 'center'})")
  end

  it 'captures the card grid' do # rubocop:disable RSpec/NoExpectationExample
    metadata = { locale: I18n.default_locale, role: 'visitor', feature_set: 'card_block', flow: 'card_grid',
                 source_spec: self.class.metadata[:file_path] }
    text = 'Neighbouring card blocks form a two column grid, one column on small screens.'
    BetterTogether::CapybaraScreenshotEngine.capture(
      'card_grid', device: :both, metadata:,
                   callouts: [{ id: 'card_grid', selector: '.page-card-grid', title: 'Card grid', bullets: [text] }],
                   narrative: { title: 'Card grid', audience: %w[organizer developer], journey_step: text,
                                callouts: [{ id: 'card_grid', title: 'Card grid', description: text }],
                                accessibility_notes: 'Each card has a heading and a named link.' }
    ) { open_page }
    BetterTogether::CapybaraScreenshotEngine.capture('card_grid_plain', device: :both, metadata:) { open_page }
  end

  it 'has no accessibility violations in the grid' do
    open_page

    expect(page).to be_axe_clean.within('.page-card-grid').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end
end
