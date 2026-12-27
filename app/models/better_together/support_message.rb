# frozen_string_literal: true

module BetterTogether
  # One entry in a support request thread.
  class SupportMessage < PlatformRecord
    KINDS = %w[reply internal_note system].index_by(&:itself).freeze

    MAX_BODY = 20_000
    MAX_FILES = 5
    MAX_FILE_SIZE = 10.megabytes
    FILE_TYPES = %w[image/png image/jpeg image/gif image/webp application/pdf text/plain].freeze

    # Set while planting a seed packet, which carries from_guest as it was.
    attr_accessor :planted

    encrypts :body
    has_many_attached :files

    belongs_to :support_request, class_name: 'BetterTogether::SupportRequest', inverse_of: :messages
    belongs_to :author, class_name: 'BetterTogether::Person', optional: true

    enum :kind, KINDS, prefix: true, validate: true, default: 'reply'
    enum :source, BetterTogether::SupportRequest::SOURCES, prefix: true, validate: true, default: 'web'

    validates :body, presence: true, length: { maximum: MAX_BODY }
    validate :files_within_limits

    # A message always sits on its request's platform.
    before_validation -> { self.platform = support_request.platform if support_request }

    before_validation :mark_from_guest, on: :create, unless: :planted

    # Moves the request up its lists. Not `touch: true`, which would bump the lock version and
    # make two replies (or a reply and a file) collide.
    after_create :mark_request_active, unless: :kind_internal_note?

    private

    def mark_from_guest
      self.from_guest = (author_id.nil? && kind_reply? && support_request&.from_guest?) || false
    end

    def mark_request_active
      # The SQL string form leaves lock_version alone; the hash form would increment it.
      BetterTogether::SupportRequest.where(id: support_request_id)
                                    .update_all(['updated_at = ?', Time.current]) # rubocop:disable Rails/SkipsModelValidations
    end

    def files_within_limits
      return unless files.attached?

      errors.add(:files, :too_many, count: MAX_FILES) if files.size > MAX_FILES
      files.map(&:blob).each { |blob| check_file(blob) }
    end

    def check_file(blob)
      errors.add(:files, :too_large) if blob.byte_size > MAX_FILE_SIZE
      errors.add(:files, :type_not_allowed) unless FILE_TYPES.include?(blob.content_type)
    end
  end
end
