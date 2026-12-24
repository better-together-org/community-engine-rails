# frozen_string_literal: true

require 'storext'

module BetterTogether
  module Content
    # Allows the user to ceate and display image content
    class Image < Block
      include ::Storext.model
      include Base64ImageInput
      include AttachableBlock

      CONTENT_TYPES = %w[image/jpeg image/png image/gif image/webp image/svg+xml].freeze

      has_one_attached :media

      delegate :url, to: :media

      # API clients send the image as base64 (media_data); the caption is then required, as it is the image's text.
      accepts_base64_image :media_data, attachment: :media, filename_field: :media_filename, default_name: 'image'
      validate :caption_required_for_api_images

      translates :attribution, :alt_text, :caption, :attribution_url, :link_url, type: :string

      validates :attribution_url,
                format: {
                  with: %r{\A(http|https)://[a-zA-Z0-9\-.]+\.[a-z]{2,}(/\S*)?\z},
                  allow_blank: true,
                  message: 'must be a valid URL starting with "http" or "https"'
                }

      # Where the picture sits against the words after it: across the width, or beside them.
      PLACEMENTS = %w[full start end].freeze

      store_attributes :content_data do
        placement String, default: 'full'
      end

      validates :placement, inclusion: { in: PLACEMENTS }

      def inline_classes
        beside = "bt-picture-beside bt-picture-beside--#{placement}" unless placement == 'full'
        [super, beside].compact.join(' ')
      end

      # Where the picture leads when clicked: a full http(s) address or a path on this site (`/en/about`).
      # Checked in every locale: a page rendered in French uses the French value, not the first one present.
      LINK_URL_FORMAT = %r{\A(https?://[a-zA-Z0-9\-.]+\.[a-z]{2,}(/\S*)?|/(?!/)\S*)\z}
      validate :link_url_valid_in_every_locale

      validates :media,
                presence: true,
                attached: true,
                content_type: CONTENT_TYPES,
                size: { less_than: 100.megabytes, message: 'is too large' }

      def link_url_valid_in_every_locale
        I18n.available_locales.each do |locale|
          value = public_send(:"link_url_#{locale}")
          next if value.blank? || LINK_URL_FORMAT.match?(value)

          errors.add(:"link_url_#{locale}", :invalid, message: 'must be an http(s) address or a path starting with /')
        end
      end

      def self.content_addable?(actor: nil) # rubocop:disable Lint/UnusedMethodArgument
        true
      end

      def self.extra_permitted_attributes
        super + %i[media link_url]
      end

      # Human label for pickers: caption, then alt text, then the file name.
      def picker_label
        caption.presence || alt_text.presence || media.filename.to_s.presence || to_s
      end

      def attachable_plain_text_representation(_caption = nil)
        caption.presence || '[Image]'
      end

      private

      def caption_required_for_api_images
        errors.add(:caption, :blank) if (media_data.present? || media_data_received?) && caption.blank?
      end
    end
  end
end
