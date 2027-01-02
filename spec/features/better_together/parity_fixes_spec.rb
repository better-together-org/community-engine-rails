# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Parity walk fixes', :js, :no_auth do
  include BetterTogether::CapybaraFeatureHelpers

  let!(:platform) do
    configure_host_platform.tap do |record|
      record.update!(privacy: 'public')
      Current.platform = record
    end
  end

  after { Current.platform = nil }

  it 'saves a date-only event again after changing only its name' do
    capybara_login_as_platform_manager
    manager = BetterTogether::User.find_by!(email: 'manager@example.test')
    start = 30.days.from_now.change(hour: 12)
    event = create(:better_together_event, platform:, creator: manager.person, name: 'Day walk', date_precision: 'day',
                                           duration_minutes: nil, starts_at: start, ends_at: start)

    visit "/en/events/#{event.slug}/edit"
    find('[name="event[name_en]"]').set('Day walk renamed')
    first(:button, 'Save Event').click

    expect(page).to have_css('.alert', wait: 10)
    expect(event.reload.name).to eq('Day walk renamed')
  end

  it 'opens the tab holding a linked heading, on arrival and from a link on the page' do
    record = create(:better_together_page, platform:, privacy: 'public', published_at: 1.day.ago,
                                           slug: 'tabbed-anchor-page')
    [['First', '<p><a href="#section-notes-2">Later notes</a></p><h2>Notes</h2>'], ['Second', '<h2>Notes</h2>']]
      .each_with_index do |(label, html), position|
        block = create(:better_together_content_rich_text, content_html: html, tab_label_en: label, platform:)
        record.page_blocks.create!(block:, position:)
      end

    visit "/en/#{record.slug}#section-notes-2"
    expect(page).to have_css('#section-notes-2', visible: true)

    find('[role=tab]', text: 'First').click
    click_link 'Later notes'
    expect(page).to have_css('#section-notes-2', visible: true)
    expect(page).to have_css('[role=tab][aria-selected=true]', text: 'Second')
  end

  it 'uses readable outline button colours in dark mode' do
    visit '/en'
    colour = page.evaluate_script(<<~JS)
      (() => {
        document.documentElement.setAttribute('data-bs-theme', 'dark');
        const button = document.body.appendChild(document.createElement('button'));
        button.className = 'btn btn-outline-secondary';
        return getComputedStyle(button).color;
      })()
    JS

    expect(colour).to eq('rgb(167, 172, 177)')
  end
end
