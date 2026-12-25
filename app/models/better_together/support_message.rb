# frozen_string_literal: true

module BetterTogether
  # One entry in a support request thread.
  class SupportMessage < PlatformRecord
    KINDS = %w[reply internal_note system].index_by(&:itself).freeze

    encrypts :body

    belongs_to :support_request, class_name: 'BetterTogether::SupportRequest', inverse_of: :messages
    belongs_to :author, class_name: 'BetterTogether::Person', optional: true

    enum :kind, KINDS, prefix: true, validate: true, default: 'reply'
    enum :source, BetterTogether::SupportRequest::SOURCES, prefix: true, validate: true, default: 'web'

    validates :body, presence: true, length: { maximum: 20_000 }

    # A message always sits on its request's platform.
    before_validation -> { self.platform = support_request.platform if support_request }
  end
end
