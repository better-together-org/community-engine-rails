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
    include PublicationFileRetraction
    include SitemapRefreshable
    include Reportable
    include Metrics::Shareable
    include Searchable

    belongs_to :volume, class_name: 'BetterTogether::PublicationVolume', foreign_key: :publication_volume_id,
                        inverse_of: :issues
    belongs_to :upload, class_name: 'BetterTogether::Upload', optional: true
    has_many :articles, -> { order(:position, :start_page) },
             class_name: 'BetterTogether::PublicationArticle', inverse_of: :issue,
             foreign_key: :publication_issue_id, dependent: :destroy

    has_many :pages, -> { order(:number) },
             class_name: 'BetterTogether::PublicationIssuePage', inverse_of: :issue,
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
    accepts_nested_attributes_for :articles, allow_destroy: true, reject_if: :blank_article_row?

    validate :upload_must_be_a_pdf

    validates :page_count, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true

    # Page pictures show the file's content, so they do not outlive it.
    after_update -> { pages.destroy_all }, if: -> { saved_change_to_upload_id? && upload_id_before_last_save }

    # Published and public, in a publication that is too.
    def self.open_to_everyone
      publications = BetterTogether::Publication.published.privacy_public
      volumes = BetterTogether::PublicationVolume.where(publication_id: publications.select(:id))
      published.privacy_public.where(publication_volume_id: volumes.select(:id))
    end

    # By issue date, undated issues last; publication time separates volumes that share a number.
    def self.newest_first
      reorder(arel_table[:issue_date].desc.nulls_last, arel_table[:published_at].desc.nulls_last,
              arel_table[:number].desc)
    end

    def self.credits_listable?
      true
    end

    def self.contribution_roles
      [BetterTogether::Authorship::EDITOR_ROLE, BetterTogether::Authorship::PHOTOGRAPHER_ROLE,
       BetterTogether::Authorship::ARTIST_ROLE, BetterTogether::Authorship::COVER_ARTIST_ROLE]
    end

    # Redefining this replaces Translatable's list, so the localized names are added back.
    def self.extra_permitted_attributes
      super + localized_attribute_list +
        %i[publication_volume_id upload_id number issue_date page_count title overview cover_image remove_cover_image] +
        [{ articles_attributes: nested_article_attributes }]
    end

    # A contents row belongs to the issue being edited and cannot be sent to another one.
    def self.nested_article_attributes
      BetterTogether::PublicationArticle.permitted_attributes(id: true, destroy: true) - %i[publication_issue_id]
    end

    def to_s
      title.presence || "#{self.class.model_name.human} #{number}"
    end

    searchable pg_search: {
      against: [:number],
      using: { tsearch: { prefix: true, dictionary: 'simple' } }
    }

    def self.search_relation = all.preload(:string_translations, :rich_text_translations)

    def as_indexed_json
      { title: to_s, overview: overview&.to_plain_text }
    end

    private

    # A contents row the person added and then left empty.
    def blank_article_row?(row)
      row['id'].blank? && row.values_at('title', 'start_page').all?(&:blank?) && row['contributions_attributes'].blank?
    end

    def upload_must_be_a_pdf
      return unless upload_id_changed? && upload&.attached? && upload.content_type != 'application/pdf'

      errors.add(:upload_id, I18n.t('better_together.publications.form.not_a_pdf'))
    end

    def open_issues = self.class.open_to_everyone.where(id:)

    def platform_parent_name = :volume
    def platform_linked_names = %i[volume upload]

    def moved_to_another_publisher?
      publication_volume_id_changed? &&
        BetterTogether::PublicationVolume.find_by(id: publication_volume_id_was)&.publication_id != volume&.publication_id
    end
  end
end
