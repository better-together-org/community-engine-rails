# frozen_string_literal: true

module BetterTogether
  # A periodical published by a community: the parent of its volumes, issues and articles.
  class Publication < PlatformRecord
    include Attachments::Images
    include Authorable
    include Identifier
    include Privacy
    include Publishable
    include Translatable
    include PublicationPlatformConsistency
    include PublicationFileRetraction
    include SitemapRefreshable
    include Searchable

    belongs_to :community, class_name: 'BetterTogether::Community'
    has_many :volumes, class_name: 'BetterTogether::PublicationVolume', inverse_of: :publication,
                       dependent: :destroy

    translates :title, type: :string
    translates :description, backend: :action_text

    attachable_cover_image
    configure_attachment_cleanup

    validates :community, :title, presence: true

    def self.credits_listable?
      true
    end

    def self.contribution_roles
      [BetterTogether::Authorship::EDITOR_ROLE]
    end

    # Redefining this replaces Translatable's list, so the localized names are added back.
    def self.extra_permitted_attributes
      super + localized_attribute_list + %i[community_id description cover_image remove_cover_image]
    end

    def to_s = title

    searchable pg_search: {
      against: [:identifier],
      using: { tsearch: { prefix: true, dictionary: 'simple' } }
    }

    def self.search_relation = all.preload(:string_translations, :rich_text_translations)

    def as_indexed_json
      { title: title, description: description&.to_plain_text }
    end

    private

    def open_issues
      BetterTogether::PublicationIssue.open_to_everyone
                                      .where(publication_volume_id: volumes.unscope(:order).select(:id))
    end

    def platform_parent_name = :community
    def moved_to_another_publisher? = community_id_changed?
  end
end
