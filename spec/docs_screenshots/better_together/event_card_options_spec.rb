# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for event main pages and card options', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let!(:organizer) { find_or_create_test_user('organizer@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:host_platform) do
    configure_host_platform.tap do |platform|
      platform.update!(privacy: 'public', requires_invitation: false, allow_membership_requests: false)
    end
  end
  let!(:report) do
    create(:better_together_page, title: 'What happened at the gathering', platform: host_platform,
                                  privacy: 'public', published_at: 1.day.ago)
  end
  let!(:event) do
    create(:event, name: 'Autumn gathering', platform: host_platform, creator: organizer.person, privacy: 'public',
                   main_page: report).tap { |record| attach_poster(record) }
  end
  let!(:block) do
    create(:content_events_block, privacy: 'public', event_scope: 'all', resource_ids: [event.id].to_json,
                                  card_image_shape: 'portrait', show_hosts: 'false', show_privacy: 'false',
                                  show_summary: 'true')
  end
  let!(:page_with_cards) do
    create(:better_together_page, title: 'Past gatherings', platform: host_platform, privacy: 'public',
                                  published_at: 1.day.ago).tap { |page| page.page_blocks.create!(block:, position: 0) }
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after { Current.platform = nil }

  # A tall picture, so the screenshot shows that a poster is not cropped.
  def attach_poster(record)
    sheet = Vips::Image.black(612, 792, bands: 3) + [24, 90, 70]
    poster = sheet.draw_rect([253, 189, 226], 40, 40, 532, 180, fill: true)
                  .draw_rect([238, 114, 42], 40, 640, 532, 112, fill: true)
    record.cover_image.attach(io: StringIO.new(poster.cast(:uchar).write_to_buffer('.png')),
                              filename: 'poster.png', content_type: 'image/png')
  end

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

  def open_cards
    visit better_together.render_page_path(page_with_cards.slug, locale: I18n.default_locale)
    expect(page).to have_css(".events-block-collection .event-card a[href$='#{report.slug}']", count: 2)
    wait_for_pictures('.events-block-collection')
    # The theme scrolls smoothly, which would still be moving when the outline is measured.
    page.execute_script("document.querySelector('.events-block-collection').scrollIntoView({block: 'start', behavior: 'instant'})")
  end

  def open_form
    capybara_sign_in_user(organizer.email, 'SecureTest123!@#')
    visit better_together.edit_event_path(event, locale: I18n.default_locale)
    scroll_to(find('#event-main-page-field', visible: :all), align: :center)
  end

  def open_block_form
    capybara_sign_in_user(organizer.email, 'SecureTest123!@#')
    visit better_together.edit_content_block_path(block, locale: I18n.default_locale)
    scroll_to(find('.events-block-card-options', visible: :all), align: :center)
  end

  def shoot(name, selector, title, text, &)
    metadata = { locale: I18n.default_locale, role: 'event_organizer', feature_set: 'event_card_options', flow: name,
                 source_spec: self.class.metadata[:file_path] }
    BetterTogether::CapybaraScreenshotEngine.capture(
      name, device: :both, metadata:, callouts: [{ id: name, selector:, title:, bullets: [text] }],
            narrative: { title:, audience: %w[organizer developer], journey_step: text,
                         callouts: [{ id: name, title:, description: text }],
                         accessibility_notes: 'Links stay keyboard reachable; choices are labelled controls.' }, &
    )
    BetterTogether::CapybaraScreenshotEngine.capture("#{name}_plain", device: :both, metadata:, &)
  end

  it 'captures the cards' do # rubocop:disable RSpec/NoExpectationExample
    shoot('event_card_options_cards', '.events-block-collection .event-card', 'Card opens the main page',
          'The title and picture lead to the page that tells the story.') { open_cards }
  end

  it 'captures the form field' do # rubocop:disable RSpec/NoExpectationExample
    shoot('event_card_options_form', '#event-main-page-field', 'Main page',
          'Choose the page this event card should open.') { open_form }
  end

  it 'captures the block settings' do # rubocop:disable RSpec/NoExpectationExample
    shoot('event_card_options_block', '.events-block-card-options', 'Event card settings',
          'Choose the picture shape and what each card shows.') { open_block_form }
  end
end
