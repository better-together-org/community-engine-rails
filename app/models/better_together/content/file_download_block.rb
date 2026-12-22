# frozen_string_literal: true

module BetterTogether
  module Content
    # Links an Upload as a titled download with its type and size.
    class FileDownloadBlock < Block
      include Translatable

      translates :label, type: :string
      translates :description, type: :text

      store_attributes :content_data do
        upload_id String, default: ''
        open_inline String, default: 'false'
      end

      validates :upload_id, presence: true

      # Where the preview comes from: an image the editor attached, else the first page of the file when Active
      # Storage can draw one (a PDF needs poppler-utils or mupdf-tools on the host), else the file type icon.
      PREVIEW_SIZE = [320, 420].freeze

      has_one_attached :preview_image

      validates :preview_image,
                content_type: BetterTogether::Content::Image::CONTENT_TYPES,
                size: { less_than: 10.megabytes },
                if: -> { preview_image.attached? }

      def self.extra_permitted_attributes
        super + %i[upload_id open_inline label description preview_image]
      end

      def open_inline?
        open_inline.to_s == 'true'
      end

      def self.seed_references
        { upload: { to: :upload, many: false } }
      end

      def upload=(record)
        self.upload_id = record&.id.to_s
      end

      def upload
        return nil if upload_id.blank?

        platform_records(BetterTogether::Upload).find_by(id: upload_id)
      end

      # The attachment to show as the card's picture, or nil for the icon. Pictures are served by their own blob,
      # not under the upload's access rules, so they are only offered for a public upload: a private file's cover
      # must not be reachable through a public block.
      def preview_source
        record = upload
        return nil unless record&.effective_privacy_public?
        return preview_image if preview_image.attached?

        drawable_file(record)
      end

      def drawable_file(record)
        file = record.file
        file if file.attached? && file.previewable?
      end

      # A sized preview of the file's first page, for sources that are not already an image.
      def preview_representation
        source = preview_source
        return nil if source.nil?
        return source if source == preview_image

        source.preview(resize_to_limit: PREVIEW_SIZE)
      end

      # Block label, falling back to the upload's own name, then its filename.
      def display_label
        label.presence || upload&.name.presence || upload&.filename.to_s
      end
    end
  end
end
