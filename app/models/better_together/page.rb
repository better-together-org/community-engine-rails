# frozen_string_literal: true

require 'storext'

module BetterTogether
  # An informational document used to display custom content to the user
  class Page < PlatformRecord # rubocop:disable Metrics/ClassLength
    include Attachments::Images
    include Authorable
    include Base64ImageInput
    # When adding authors via `author_ids=` or association ops, controllers can
    # set BetterTogether::Authorship.creator_context_id = current_person.id
    # to stamp newly-created authorships with the acting person.
    include Categorizable
    include CategoryIdentifiers
    include CommunityAssignable
    include Creatable
    include Federatable
    include Identifier
    include NamespacedSlug
    include Metrics::Shareable
    include Metrics::Viewable
    include Protected
    include Privacy
    include Publishable
    include Reportable
    include Searchable
    include Seedable
    include Shortlinkable
    include SitemapRefreshable
    include TrackedActivity
    include ::Storext.model

    belongs_to :community, class_name: 'BetterTogether::Community', optional: true

    attachable_feature_image
    accepts_base64_image :feature_image_data, attachment: :feature_image, filename_field: :feature_image_filename,
                                              default_name: 'feature'
    configure_attachment_cleanup

    before_validation :sync_name_and_title

    categorizable

    PAGE_LAYOUTS = [
      'layouts/better_together/page',
      'layouts/better_together/page_with_nav',
      'layouts/better_together/full_width_page'
    ].freeze

    store_attributes :display_settings do
      show_title Boolean, default: true
      contributors_display_visibility String, default: 'inherit'
    end

    has_many :page_blocks, -> { positioned }, dependent: :destroy, class_name: 'BetterTogether::Content::PageBlock'
    has_many :blocks, through: :page_blocks
    has_many :image_blocks, -> { where(type: 'BetterTogether::Content::Image') }, through: :page_blocks, source: :block
    has_many :markdown_blocks, lambda {
      where(type: 'BetterTogether::Content::Markdown')
    }, through: :page_blocks, source: :block
    has_many :rich_text_blocks, lambda {
      where(type: 'BetterTogether::Content::RichText')
    }, through: :page_blocks, source: :block
    has_many :template_blocks, lambda {
      where(type: 'BetterTogether::Content::Template')
    }, through: :page_blocks, source: :block

    # Navigation items that link to this page (polymorphic linkable association)
    has_many :navigation_items,
             as: :linkable,
             class_name: 'BetterTogether::NavigationItem',
             dependent: :nullify

    belongs_to :sidebar_nav, class_name: 'BetterTogether::NavigationArea', optional: true

    # Declared so the model loads before the column exists (from-scratch migration runs).
    attribute :section_nav_placement, :string, default: 'side'
    enum :section_nav_placement, { side: 'side', top: 'top' }, prefix: :section_nav, validate: true
    belongs_to :creator, class_name: 'BetterTogether::Person', optional: true, inverse_of: :created_pages

    accepts_nested_attributes_for :page_blocks, allow_destroy: true

    validate :sidebar_nav_belongs_to_platform, if: :sidebar_nav_id_changed?

    translates :title, type: :string
    alias name title

    # Optional fuller title for the browser tab, search results and link previews.
    translates :seo_title, type: :string

    translates :content, backend: :action_text

    slugged :title, min_length: 1, slug_uniqueness: false

    self.parameterize_slug = false # Allows us to keep forward slashes in the slug (for now)

    searchable

    # Validations
    validates :title, presence: true
    validates :seo_title, length: { maximum: 255 }
    validates :layout, inclusion: { in: PAGE_LAYOUTS }, allow_blank: true
    validates :platform_id, presence: true
    validates :source_id, uniqueness: { scope: :platform_id }, allow_blank: true
    validates :contributors_display_visibility,
              inclusion: { in: BetterTogether::Authorable::CONTRIBUTOR_DISPLAY_VISIBILITIES }

    # Automatically grant the page creator an authorship record only when no
    # explicit human or robot authors were selected during creation.
    after_commit :add_creator_as_author, on: :create

    # Touch associated navigation_items to invalidate navigation cache when page title changes
    # Use title_previously_changed? for Mobility-translated attributes
    after_save :touch_navigation_items, if: :title_previously_changed?

    # Update updated_at when title translation changes (for touch: true on navigation_items)
    # This is needed because Mobility stores translations in a separate table
    after_save :update_timestamp_for_title_change, if: :title_previously_changed?

    # Scopes
    scope :published, -> { where.not(published_at: nil).where('published_at <= ?', Time.zone.now) }
    scope :by_publication_date, -> { order(published_at: :desc) }

    # Every block of the page, in position order. A hero is a block like any other.
    def content_blocks
      @content_blocks ||= blocks.with_attached_background_image_file.with_translations
    end

    # Deprecated: the first hero block's background, only used as a share image fallback for one release.
    def primary_image
      heroes = blocks.where(type: 'BetterTogether::Content::Hero').with_attached_background_image_file
      heroes.detect { |hero| hero.background_image_file.attached? }&.background_image_file
    end

    # The picture used for link previews: the feature image, else the hero block background
    # (deprecated fallback for one release), else nil so the caller falls back to the site logo.
    def share_image
      return feature_image if feature_image.attached?

      hero_image = primary_image
      hero_image if hero_image&.attached?
    end

    # True when a visible hero already shows the feature image (same blob), so the banner would
    # draw the picture twice.
    def hero_shows_feature_image?(visible_blocks)
      return false unless feature_image.attached?

      visible_blocks.any? do |block|
        block.is_a?(BetterTogether::Content::Hero) && block.background_image_file.attached? &&
          block.background_image_file.blob_id == feature_image.blob_id
      end
    end

    # The banner renders when there is a feature image that no visible hero already shows.
    def feature_banner?(visible_blocks)
      feature_image.attached? && !hero_shows_feature_image?(visible_blocks)
    end

    # Where the title is shown, given the page's visible blocks in order:
    #   :hero    the first block is a hero, which carries the page heading
    #   :banner  the banner renders, so the title is the banner heading
    #   :heading a plain h1 above the content
    # Only :banner and :heading are controlled by show_title.
    def title_placement(visible_blocks)
      return :hero if visible_blocks.first.is_a?(BetterTogether::Content::Hero)

      feature_banner?(visible_blocks) ? :banner : :heading
    end

    # Payload for search indexing (database fallback and future external backends).
    # Includes block content so full-text search can match text that only lives
    # inside a block (e.g. markdown source) rather than a direct Page column.
    # Only publicly-visible block text is indexed (blocks and template blocks
    # alike): a non-public block must not make its page a search hit for people
    # who could not see that block (mirrors Content::BlockPolicy).
    def as_indexed_json
      {
        title: title,
        meta_description: meta_description,
        keywords: keywords,
        content: content&.to_plain_text,
        blocks: indexed_blocks,
        template_blocks: indexed_template_blocks
      }.with_indifferent_access
    end

    def published?
      published_at.present? && published_at < Time.zone.now
    end

    def select_option_title
      "#{title} (#{slug})"
    end

    def to_s
      title
    end

    def url
      "#{::BetterTogether.base_url_with_locale(platform: platform || ::Current.platform)}/#{slug}"
    end

    def mirrored?
      source_id.present? || last_synced_at.present? || platform&.remote?
    end

    def preserved_remote_uuid?
      source_id.blank? && platform&.remote?
    end

    def source_identifier
      source_id.presence || id
    end

    def local_to_platform?(local_platform = Current.platform)
      return true if platform_id.blank?
      return false unless local_platform

      platform_id == local_platform.id
    end

    def remote_to_platform?(local_platform = Current.platform)
      mirrored? && !local_to_platform?(local_platform)
    end

    private

    def indexed_blocks
      content_blocks.select { |block| publicly_indexable_block?(block) }
                    .filter_map { |block| indexed_block_text(block) }
    end

    def indexed_template_blocks
      template_blocks.select { |block| publicly_indexable_block?(block) }
                     .map { |block| indexed_template_block(block) }
    end

    def indexed_block_text(block)
      return block.rendered_plain_text if block.respond_to?(:rendered_plain_text)
      return block.content if block.respond_to?(:content) && block.content.is_a?(String)

      nil
    end

    # A block's text is indexed only when it is both visible and public. Blocks
    # that predate the privacy column, or lack it, fall back to "index it".
    def publicly_indexable_block?(block)
      return true unless block.respond_to?(:privacy_public?)

      visible = block.respond_to?(:visible?) ? block.visible? : true
      visible && block.effective_privacy_public?
    end

    # Template blocks render their content from a file rather than storing it directly,
    # so their rendered text (per locale) has to be indexed separately from indexed_block_text.
    def indexed_template_block(block)
      {
        template_path: block.template_path,
        indexed_localized_content: block.indexed_localized_content
      }
    end

    def sync_name_and_title
      self.name = title if respond_to?(:name) && name.blank? && title.present?
      self.title = name if title.blank? && name.present?
    end

    # Touch navigation areas for all navigation items that link to this page
    # to invalidate their navigation area cache. We only touch each distinct
    # navigation area once to avoid redundant writes when multiple items in
    # the same area link to this page.
    def sidebar_nav_belongs_to_platform
      return if sidebar_nav.nil? || [nil, platform_id].include?(sidebar_nav.platform_id)

      errors.add(:sidebar_nav, :invalid)
    end

    def touch_navigation_items
      return if BetterTogether.skip_navigation_touches

      navigation_area_ids = navigation_items.select(:navigation_area_id).distinct.pluck(:navigation_area_id).compact
      return if navigation_area_ids.empty?

      BetterTogether::NavigationArea.where(id: navigation_area_ids).find_each do |navigation_area|
        navigation_area.touch
      rescue ActiveRecord::StaleObjectError
        # Retry once with a fresh reload
        navigation_area.reload.touch
      end
    end

    # Update the page's updated_at timestamp when title translation changes
    # This is needed because Mobility stores translations in a separate table,
    # so changing the title doesn't automatically update the Page's updated_at.
    # This allows the touch: true on navigation_items to work correctly.
    def update_timestamp_for_title_change
      # Skip callbacks and validations but update the timestamp
      # Then manually touch associated navigation items
      update_columns(updated_at: Time.current)

      # Manually trigger touch on navigation items since update_columns bypasses callbacks
      navigation_items.find_each(&:touch)
    end
  end
end
