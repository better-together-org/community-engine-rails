# frozen_string_literal: true

module BetterTogether
  # A numbered volume of a publication. Its visibility is the publication's.
  class PublicationVolume < PlatformRecord
    include Attachments::Images
    include Translatable
    include PublicationPlatformConsistency

    belongs_to :publication, class_name: 'BetterTogether::Publication', inverse_of: :volumes
    has_many :issues, class_name: 'BetterTogether::PublicationIssue', inverse_of: :volume,
                      foreign_key: :publication_volume_id, dependent: :destroy

    translates :title, type: :string
    translates :description, backend: :action_text

    attachable_cover_image
    configure_attachment_cleanup

    delegate :community, to: :publication, allow_nil: true

    validates :number, presence: true,
                       numericality: { only_integer: true, greater_than: 0 },
                       uniqueness: { scope: :publication_id }
    validates :year, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true

    # Redefining this replaces Translatable's list, so the localized names are added back.
    def self.extra_permitted_attributes
      super + localized_attribute_list + %i[publication_id number year title description cover_image remove_cover_image]
    end

    def to_s
      title.presence || "#{self.class.model_name.human} #{number}"
    end

    private

    def platform_parent_name = :publication
    def moved_to_another_publisher? = publication_id_changed?
  end
end
