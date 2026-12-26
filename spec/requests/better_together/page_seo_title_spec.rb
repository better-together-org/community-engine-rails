# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Page search and browser title', :as_platform_manager do
  let(:locale) { I18n.default_locale }
  let(:host_platform) { BetterTogether::Platform.find_by(host: true) }
  let(:record) do
    create(:better_together_page, title: 'Mission', seo_title: 'Mission | About Us', platform: host_platform,
                                  privacy: 'public', published_at: 1.day.ago,
                                  slug: "seo-title-#{SecureRandom.hex(3)}")
  end

  def head_title
    Nokogiri::HTML5(response.body).at_css('head title').text.squish
  end

  def og_title
    Nokogiri::HTML5(response.body).at_css('meta[property="og:title"]')['content']
  end

  it 'uses it in the browser title and link preview, keeping the heading as the page title' do
    get better_together.render_page_path(path: record.slug, locale:)

    expect(head_title).to eq("Mission | About Us | #{host_platform.name}")
    expect(og_title).to include('Mission | About Us')
    expect(Nokogiri::HTML5(response.body).at_css('h1.page-title').text.strip).to eq('Mission')
  end

  it 'falls back to the page title when blank' do
    record.update!(seo_title: '')

    get better_together.render_page_path(path: record.slug, locale:)

    expect(head_title).to eq("Mission | #{host_platform.name}")
  end

  it 'saves the value from the edit form' do
    patch better_together.page_path(record, locale:), params: { page: { seo_title_en: 'Our mission' } }

    expect(record.reload.seo_title).to eq('Our mission')
  end
end
