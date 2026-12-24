# frozen_string_literal: true

module BetterTogether
  module Content
    # Lets visitors read an uploaded PDF on the page, in the vendored PDF.js viewer.
    class PdfReaderBlock < Block
      include Translatable

      translates :label, type: :string

      store_attributes :content_data do
        upload_id String, default: ''
        start_page String, default: ''
      end

      validates :upload_id, presence: true
      validates :start_page, numericality: { only_integer: true, greater_than: 0 }, allow_blank: true
      validate :upload_must_be_a_pdf

      def self.extra_permitted_attributes
        super + %i[upload_id start_page label]
      end

      def self.seed_references
        { upload: { to: :upload, many: false } }
      end

      def upload=(record)
        self.upload_id = record&.id.to_s
      end

      def upload
        return nil if upload_id.blank?

        BetterTogether::Upload.in_current_platform(platform).find_by(id: upload_id)
      end

      def display_label
        label.presence || upload&.name.presence || upload&.filename.to_s
      end

      private

      def upload_must_be_a_pdf
        record = upload
        return unless record&.attached?

        return if record.content_type == 'application/pdf'

        errors.add(:upload_id, I18n.t('better_together.content.blocks.pdf_reader_block.not_a_pdf'))
      end
    end
  end
end
