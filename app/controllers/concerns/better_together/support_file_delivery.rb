# frozen_string_literal: true

module BetterTogether
  # Sends a thread attachment, and only once content scanning has released it.
  module SupportFileDelivery
    extend ActiveSupport::Concern

    private

    def send_support_file(message, file_id)
      file = message.files.find(file_id)
      return head :not_found unless BetterTogether::ContentSecurity::BlobAccessPolicy.catch_all_releasable?(file.blob)

      send_data file.download, filename: file.filename.to_s, type: file.content_type, disposition: 'attachment'
    end
  end
end
