# frozen_string_literal: true

require 'storext'

module BetterTogether
  # Represents a blog post
  class Post < PlatformRecord # rubocop:todo Metrics/ClassLength
    include Attachments::Images
    include Authorable
    include BlockFilterable
    include FriendlySlug
    include Categorizable
    include Commentable
    include Creatable
    include Federatable
    include Identifier
    include KeepsEvidence
    include Metrics::Shareable
    include Metrics::Viewable
    include Privacy
    include Publishable
    include Reportable
    include Searchable
    include Seedable
    include Shortlinkable
    include SitemapRefreshable
    include TrackedActivity
    include ::Storext.model
    include CommunityAssignable
    include CategoryIdentifiers
    include PinnableTimestamps
    include BlockAttachments
    include Base64ImageInput

    belongs_to :community, class_name: 'BetterTogether::Community', optional: true

    # located_in(place) works through the community: a post counts as located wherever its community is. Posts have
    # no location row of their own in the engine (a host app may add one), so only the scope is included.
    include Geography::Locatable::LocatedIn

    inherit_location_from :community

    attachable_cover_image
    accepts_base64_image :cover_image_data, attachment: :cover_image, filename_field: :cover_image_filename,
                                            default_name: 'cover'

    # Write-only: an existing block featured at the top of a new post, ahead of attachment_block_ids.
    attr_accessor :video_block_id

    validate :video_block_must_be_attachable, on: :create
    after_save { self.video_block_id = nil }

    categorizable

    store_attributes :display_settings do
      contributors_display_visibility String, default: 'inherit'
    end

    translates :title, type: :string
    alias name title
    translates :content, backend: :action_text

    # Identifier already enforces slug uniqueness per platform; a global check blocks two platforms
    # from using the same identifier.
    slugged :title, slug_uniqueness: false

    # A refused new post must not come back with its internal id filled in as the slug.
    after_validation { self.slug = nil if new_record? && errors.any? && slug.present? && slug == id }

    searchable pg_search: {
      against: [:identifier],
      using: {
        tsearch: {
          prefix: true,
          dictionary: 'simple'
        }
      }
    }

    validates :title,
              presence: true

    validates :content,
              presence: true
    validates :platform_id, presence: true
    validates :source_id, uniqueness: { scope: :platform_id }, allow_blank: true
    validates :contributors_display_visibility,
              inclusion: { in: BetterTogether::Authorable::CONTRIBUTOR_DISPLAY_VISIBILITIES }

    scope :latest_first, lambda {
      order(
        Arel.sql('COALESCE(better_together_posts.published_at, better_together_posts.created_at) DESC'),
        arel_table[:created_at].desc
      )
    }

    def self.card_render_includes
      includes = [
        :string_translations,
        { community: [:string_translations, { profile_image_attachment: :blob }] },
        { cover_image_attachment: :blob },
        { contributions: :author },
        { categories: { cover_image_attachment: :blob } }
      ]

      rich_text_association = reflect_on_association(:rich_text_content)&.name
      includes << rich_text_association if rich_text_association

      includes
    end

    # Automatically grant the post creator an authorship record only when no
    # explicit human or robot authors were selected during creation.
    after_commit :add_creator_as_author, on: :create

    def self.extra_permitted_attributes
      super + %i[contributors_display_visibility]
    end

    def self.permitted_attributes(id: false, destroy: false)
      super + [
        { comment_config_attributes: BetterTogether::CommentConfig.permitted_attributes(id:, destroy:) }
      ]
    end

    def to_s
      title
    end

    def locked?
      locked_at.present?
    end

    # Title and body in every language, for safety evidence.
    def evidence_text
      I18n.available_locales.filter_map do |locale|
        Mobility.with_locale(locale) { [title, content&.to_plain_text].compact_blank.join("\n\n").presence }
      end.uniq.join("\n\n")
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

    configure_attachment_cleanup

    def short_link_target_url
      BetterTogether::Engine.routes.url_helpers.post_url(self, locale: I18n.locale)
    end

    # Payload for search indexing (database fallback and future external backends).
    def as_indexed_json
      {
        title: title,
        content: content&.to_plain_text
      }
    end

    private

    def leading_attachment_ids
      new_record? ? [video_block_id].compact_blank : []
    end

    def video_block_must_be_attachable
      return if video_block_id.blank? || attachable_block(video_block_id)

      errors.add(:video_block_id, :invalid)
    end
  end
end
