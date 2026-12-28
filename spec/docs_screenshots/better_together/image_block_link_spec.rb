# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for the Image block link', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:host_platform) do
    configure_host_platform.tap do |platform|
      platform.update!(privacy: 'public', requires_invitation: false, allow_membership_requests: false)
    end
  end
  let(:photo) { Base64.strict_encode64(Rails.root.join('../../app/assets/images/cover_images/default_cover_image_community.jpg').binread) }
  let(:image_block) do
    BetterTogether::Content::Image.create!(platform: host_platform, privacy: 'public',
                                           identifier: "docs-link-img-#{SecureRandom.hex(3)}",
                                           creator: create(:better_together_person), media_data: photo,
                                           media_filename: 'poster.jpg', caption: 'Foray 2026 poster',
                                           alt_text: 'Foray 2026 poster', link_url: '/en/past-forays')
  end
  let(:page_record) do
    create(:better_together_page, title: 'Linked picture', platform: host_platform, privacy: 'public',
                                  published_at: 1.day.ago, slug: "linked-picture-#{SecureRandom.hex(3)}").tap do |record|
      record.page_blocks.create!(block: image_block, position: 0)
    end
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    page_record
  end

  after { Current.platform = nil }

  def screenshot_metadata(flow:)
    { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'image_block_link', flow:,
      source_spec: self.class.metadata[:file_path] }
  end

  def show_page
    capybara_login_as_platform_manager
    visit better_together.render_page_path(path: page_record.slug, locale: I18n.default_locale)
    expect(page).to have_css('figure a.image-block-link img', wait: 10)
    scroll_to(find('figure a.image-block-link'), align: :center)
    sleep 0.5
  end

  it 'captures a picture that links to another page' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'image_block_link',
      device: :both,
      metadata: screenshot_metadata(flow: 'image_block_link'),
      callouts: [{ id: 'linked_image', selector: 'figure a.image-block-link', title: 'Linked picture',
                   bullets: ['Clicking the picture opens the block link.'] }],
      narrative: {
        title: 'Image block: a picture that links to a page',
        audience: %w[member content_editor],
        journey_step: 'As a reader, I click a picture and arrive at the page or address its editor chose.',
        callouts: [{ id: 'linked_image', title: 'Image block link',
                     description: 'The editor sets Link URL on the block; the caption and credit stay as they were.' }],
        accessibility_notes: 'The picture keeps its alt text, which names the link target for screen readers.'
      }
    ) do
      show_page
      expect(page).to have_css('figure a.image-block-link[href="/en/past-forays"]')
    end
  end

  it 'captures the unannotated linked picture' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'image_block_link_plain',
      device: :both,
      metadata: screenshot_metadata(flow: 'image_block_link_plain')
    ) do
      show_page
      expect(page).to have_css('figure a.image-block-link[href="/en/past-forays"]')
    end
  end
end
