# frozen_string_literal: true

require 'rails_helper'

# DOM contract for an event's main page and the events block card options.
# Identifiers are targeted by spec/docs_screenshots/better_together/event_card_options_spec.rb.
RSpec.describe 'Event card options DOM contract', :as_user, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:manager) { BetterTogether::User.find_by(email: 'user@example.test').person }
  let(:report) { create(:better_together_page, platform:, privacy: 'public', published_at: 1.day.ago) }
  let(:event) { create(:event, platform:, creator: manager, privacy: 'public', main_page: report) }

  def report_path = BetterTogether::Engine.routes.url_helpers.render_page_path(report.slug, locale: I18n.default_locale)

  def cards(settings) # rubocop:disable Metrics/AbcSize
    block = create(:content_events_block, privacy: 'public', event_scope: 'all',
                                          resource_ids: [event.id].to_json, **settings)
    page = create(:better_together_page, platform:, privacy: 'public', published_at: 1.day.ago)
    page.page_blocks.create!(block:, position: 0)
    get "/#{I18n.default_locale}/#{page.slug}"
    Nokogiri::HTML(response.body).at_css('.events-block-collection')
  end

  it 'opens the main page from the card and names it on the event page' do
    expect(cards({}).at_css('.card-title a')['href']).to eq(report_path)

    get "/#{I18n.default_locale}/events/#{event.slug}"
    expect(Nokogiri::HTML(response.body).at_css('#event-main-page-link')['href']).to eq(report_path)
  end

  it 'keeps the card on the event when the main page cannot be read' do
    report.update!(published_at: nil, privacy: 'private')

    expect(cards({}).at_css('.card-title a')['href']).to include("/events/#{event.slug}")
  end

  it 'hides what the block turns off and shows tall pictures and the description' do
    grid = cards(show_hosts: 'false', show_privacy: 'false', show_summary: 'true', card_image_shape: 'portrait')

    expect(grid.at_css('.event-hosts')).to be_nil
    expect(grid.at_css('.badge.privacy, .privacy-badge')).to be_nil
    expect(grid.text).not_to include('Public')
    expect(grid.at_css('.card-img-portrait')).to be_present
    expect(grid.at_css('.event-summary')).to be_present
  end

  it 'offers the main page on the event form' do
    report
    get "/#{I18n.default_locale}/events/#{event.slug}/edit"

    expect(Nokogiri::HTML(response.body).at_css('#event-main-page-field select#event_main_page_id')).to be_present
  end

  it 'refuses a page from another platform' do
    other = create(:better_together_page, platform: create(:better_together_platform))
    event.main_page = other

    expect(event).not_to be_valid
    expect(event.errors[:main_page_id]).to be_present
  end
end
