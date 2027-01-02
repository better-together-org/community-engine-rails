# frozen_string_literal: true

# Builds a public page that renders the shared image gallery helper through a Template block.
module ImageGalleryHelpers
  GALLERY_TEMPLATE = 'better_together/test_support/gallery'
  GALLERY_FILES = %w[unsplash-community-1.jpeg unsplash-community-2.jpeg unsplash-collaborate-1.jpeg
                     unsplash-collaborate-2.jpeg].freeze

  # Identifiers and slugs carry a per-call token because feature specs leave committed rows behind.
  def build_gallery_page(files: GALLERY_FILES)
    @gallery_token = SecureRandom.hex(4)
    unless BetterTogether::Content::Template.available_templates.include?(GALLERY_TEMPLATE)
      BetterTogether::Content::Template.available_templates += [GALLERY_TEMPLATE]
    end
    @gallery_block_ids = []
    create_gallery_images(files)
    page = create(:better_together_page, slug: "gallery-spec-page-#{@gallery_token}", title: 'Harbour gallery', privacy: 'public',
                                         published_at: 1.day.ago, show_title: true)
    block = BetterTogether::Content::Template.create!(template_path: GALLERY_TEMPLATE, privacy: 'public')
    page.page_blocks.create!(block:, position: 0)
    @gallery_block_ids << block.id
    page
  end

  # Content blocks are an essential table the :deletion cleanup keeps, so a public Image block left here would show up
  # in the image library of every later feature spec on the same worker.
  def remove_gallery_blocks
    ids = Array(@gallery_block_ids)
    return if ids.empty?

    BetterTogether::Content::PageBlock.where(block_id: ids).delete_all
    BetterTogether::Content::Block.where(id: ids).find_each(&:destroy)
    @gallery_block_ids = []
  end

  def gallery_params(layout = 'grid', lightbox: false)
    { gallery_token: @gallery_token, gallery_layout: layout, gallery_lightbox: (lightbox ? '1' : '0') }
  end

  def create_gallery_images(files)
    root = BetterTogether::Engine.root.join('app/assets/images/better_together')
    files.each_with_index do |file, index|
      image = build(:better_together_content_image, identifier: "gallery-spec-#{@gallery_token}-#{index}",
                                                    alt_text: "Harbour view #{index + 1}",
                                                    caption: "Harbour caption #{index + 1}")
      image.media.attach(io: File.open(root.join(file)), filename: file, content_type: 'image/jpeg')
      image.save!
      image.media.blob.analyze
      @gallery_block_ids << image.id
    end
  end
end

RSpec.configure do |config|
  config.after { remove_gallery_blocks if respond_to?(:remove_gallery_blocks) && @gallery_block_ids.present? }
end
