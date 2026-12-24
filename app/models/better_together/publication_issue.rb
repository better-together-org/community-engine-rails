# frozen_string_literal: true

module BetterTogether
  # One issue of a volume, usually with its PDF. Draft until published.
  class PublicationIssue < PlatformRecord
    include Attachments::Images
    include Authorable
    include Privacy
    include Publishable
    include Translatable
    include PublicationPlatformConsistency
    include SitemapRefreshable
    include Reportable
    include Searchable

    belongs_to :volume, class_name: 'BetterTogether::PublicationVolume', foreign_key: :publication_volume_id,
                        inverse_of: :issues
    belongs_to :upload, class_name: 'BetterTogether::Upload', optional: true
    has_many :articles, -> { order(:position, :start_page) },
             class_name: 'BetterTogether::PublicationArticle', inverse_of: :issue,
             foreign_key: :publication_issue_id, dependent: :destroy

    translates :title, type: :string
    translates :overview, backend: :action_text

    attachable_cover_image
    configure_attachment_cleanup

    delegate :publication, to: :volume, allow_nil: true
    delegate :community, to: :publication, allow_nil: true

    validates :number, presence: true,
                       numericality: { only_integer: true, greater_than: 0 },
                       uniqueness: { scope: :publication_volume_id }
    validates :page_count, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true

    def self.contribution_roles
      [BetterTogether::Authorship::EDITOR_ROLE, BetterTogether::Authorship::PHOTOGRAPHER_ROLE,
       BetterTogether::Authorship::ARTIST_ROLE, BetterTogether::Authorship::COVER_ARTIST_ROLE]
    end

    def self.extra_permitted_attributes
      super + %i[publication_volume_id upload_id number issue_date page_count title overview cover_image
                 remove_cover_image]
    end

    def to_s
      title.presence || "#{self.class.model_name.human} #{number}"
    end

    searchable pg_search: {
      against: [:number],
      using: { tsearch: { prefix: true, dictionary: 'simple' } }
    }

    def as_indexed_json
      { title: to_s, overview: overview&.to_plain_text }
    end

    private

    def platform_parent_name = :volume
    def platform_linked_names = %i[volume upload]

    def moved_to_another_publisher?
      publication_volume_id_changed? &&
        BetterTogether::PublicationVolume.find_by(id: publication_volume_id_was)&.publication_id != volume&.publication_id
    end
  end
end
