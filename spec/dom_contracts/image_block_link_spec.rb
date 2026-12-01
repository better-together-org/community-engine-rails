# frozen_string_literal: true

require 'rails_helper'

# Stable hooks that the Image block link screenshots and styles rely on.
RSpec.describe 'Image block link DOM contract', :as_platform_manager, type: :request do
  let(:locale) { I18n.default_locale }
  let(:image) { create(:better_together_content_image, caption: 'Foray poster', link_url: '/en/past-forays') }
  let(:page_record) do
    create(:better_together_page, published_at: 1.day.ago, privacy: 'public',
                                  slug: "image-link-#{SecureRandom.hex(3)}").tap do |record|
      record.page_blocks.create!(block: image, position: 0)
    end
  end

  it 'renders the linked picture inside the figure with a stable class' do
    get better_together.render_page_path(path: page_record.slug, locale:)

    expect(response).to have_http_status(:ok)
    expect(parsed_response.css('figure a.image-block-link[href="/en/past-forays"] img.figure-img')).to be_present
  end
end
