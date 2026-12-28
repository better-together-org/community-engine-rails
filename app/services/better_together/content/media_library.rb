# frozen_string_literal: true

module BetterTogether
  module Content
    # The images an editor can pick again when filling an Image block: the person's own image uploads plus the
    # images already used by public Image blocks on the platform. Each stored file appears once however many
    # blocks share it, and a file still waiting on or failing a content-security review is left out.
    class MediaLibrary
      Entry = Data.define(:blob, :label)

      def initialize(person:, platform:, limit: 200)
        @person = person
        @platform = platform
        @limit = limit
      end

      def entries
        released = released_ids(candidates.map { |entry| entry.blob.id })
        candidates.select { |entry| released.include?(entry.blob.id) }.uniq { |entry| entry.blob.id }.first(@limit)
      end

      private

      def candidates
        @candidates ||= own_uploads + block_images
      end

      def own_uploads
        return [] unless @person

        Upload.with_creator(@person).joins(file_attachment: :blob).where(image_blob_filter)
              .includes(file_attachment: :blob).order(created_at: :desc).limit(@limit)
              .map { |upload| Entry.new(blob: upload.file.blob, label: upload.name.presence || upload.file.filename.to_s) }
      end

      def block_images
        return [] unless @platform

        Image.where(platform_id: @platform.id, privacy: 'public').joins(media_attachment: :blob).where(image_blob_filter)
             .includes(media_attachment: :blob).order(updated_at: :desc).limit(@limit)
             .map { |image| Entry.new(blob: image.media.blob, label: label_for(image)) }
      end

      def label_for(image)
        image.caption.presence || image.alt_text.presence || image.media.filename.to_s
      end

      def image_blob_filter
        ActiveStorage::Blob.arel_table[:content_type].matches('image/%')
      end

      # A file with no review subject has not been enrolled for scanning; one with subjects must be released.
      def released_ids(blob_ids)
        subjects = ContentSecurity::Subject.where(active_storage_blob_id: blob_ids).group_by(&:active_storage_blob_id)
        blob_ids.select { |id| subjects.fetch(id, []).all?(&:released_for_human_access?) }
      end
    end
  end
end
