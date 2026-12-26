# frozen_string_literal: true

module BetterTogether
  # An article listed in an issue's contents. Its visibility is the issue's.
  class PublicationArticle < PlatformRecord
    include Authorable
    include Identifier
    include Translatable
    include PublicationPlatformConsistency
    include Reportable
    include Searchable

    belongs_to :issue, class_name: 'BetterTogether::PublicationIssue', foreign_key: :publication_issue_id,
                       inverse_of: :articles

    translates :title, type: :string
    translates :summary, backend: :action_text

    delegate :publication, :privacy, :published?, to: :issue, allow_nil: true
    delegate :community, to: :publication, allow_nil: true

    before_validation { self.position ||= 0 }

    validates :title, presence: true
    validates :start_page, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
    validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

    def self.credits_listable?
      true
    end

    def self.contribution_roles
      [BetterTogether::Authorship::AUTHOR_ROLE, BetterTogether::Authorship::TRANSLATOR_ROLE,
       BetterTogether::Authorship::PHOTOGRAPHER_ROLE, BetterTogether::Authorship::ARTIST_ROLE]
    end

    # Redefining this replaces Translatable's list, so the localized names are added back.
    def self.extra_permitted_attributes
      super + localized_attribute_list + %i[publication_issue_id start_page position title summary]
    end

    def to_s = title

    searchable pg_search: {
      against: [:identifier],
      using: { tsearch: { prefix: true, dictionary: 'simple' } }
    }

    def self.search_relation = all.preload(:string_translations, :rich_text_translations)

    def as_indexed_json
      { title: title, summary: summary&.to_plain_text }
    end

    private

    def platform_parent_name = :issue

    def moved_to_another_publisher?
      return false unless publication_issue_id_changed?

      BetterTogether::PublicationIssue.find_by(id: publication_issue_id_was)&.publication&.id != publication&.id
    end
  end
end
