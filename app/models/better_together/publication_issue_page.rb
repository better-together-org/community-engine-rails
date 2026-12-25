# frozen_string_literal: true

module BetterTogether
  # A picture of one page of an issue, shown beside that page's contributors.
  class PublicationIssuePage < PlatformRecord
    include PublicationPlatformConsistency

    belongs_to :issue, class_name: 'BetterTogether::PublicationIssue', foreign_key: :publication_issue_id,
                       inverse_of: :pages

    # Raster only: every picture is shown as a resized copy.
    IMAGE_TYPES = %w[image/jpeg image/png image/webp image/gif].freeze

    has_one_attached :image do |attachable|
      attachable.variant :thumbnail, resize_to_limit: [240, 320], preprocessed: true
    end

    # privacy_public? lets the media route ask the policy before serving a signed-out visitor.
    delegate :publication, :privacy, :privacy_public?, :published?, to: :issue, allow_nil: true
    delegate :community, to: :publication, allow_nil: true

    validates :number, presence: true,
                       numericality: { only_integer: true, greater_than: 0 },
                       uniqueness: { scope: :publication_issue_id }
    validates :image, attached: true,
                      content_type: IMAGE_TYPES,
                      size: { less_than: 10.megabytes }

    def to_s = "#{issue} (#{number})"

    private

    def platform_parent_name = :issue

    def moved_to_another_publisher?
      return false unless publication_issue_id_changed?

      BetterTogether::PublicationIssue.find_by(id: publication_issue_id_was)&.publication&.id != publication&.id
    end
  end
end
