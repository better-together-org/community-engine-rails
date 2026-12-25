# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Theme palette and share buttons DOM contract', :as_platform_manager, type: :request do
  let(:platform) do
    BetterTogether::Platform.find_by!(host: true).tap do |record|
      record.update!(privacy: 'public',
                     settings: record.settings.to_h.merge('theme' => { 'secondary' => '#243542' }))
    end
  end

  it 'offers the secondary colours with swatches, preview and contrast row' do
    get "/#{I18n.default_locale}/platforms/#{platform.slug}/edit"
    html = response.parsed_body

    expect(html.at_css('input#platform_theme_secondary')['value']).to eq('#243542')
    expect(html.at_css('input#platform_theme_secondary_text')).to be_present
    expect(html.at_css('#platform-theme-preview-share .bts-share')).to be_present
    expect(html.at_css('#platform-theme-contrast-secondary_text-secondary')).to be_present
  end

  it 'keeps a named share button for each network on a public page' do
    page = create(:better_together_page, platform:, privacy: 'public', published_at: 1.day.ago)
    get "/#{I18n.default_locale}/#{page.slug}"
    links = response.parsed_body.css('.social-share-buttons a.share-button')

    expect(links.size).to eq(BetterTogether::Metrics::Share::SHAREABLE_PLATFORMS.size)
    expect(links.map { |link| link['aria-label'] }).to all(be_present)
  end
end
