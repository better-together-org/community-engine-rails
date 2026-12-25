# frozen_string_literal: true

module BetterTogether
  # Append-only record of who did what to a support request. Holds ids only.
  class SupportEvent < PlatformRecord
    ACTIONS = %w[created confirmed assigned status_changed escalated viewed].freeze

    belongs_to :support_request, class_name: 'BetterTogether::SupportRequest', inverse_of: :events
    belongs_to :actor, class_name: 'BetterTogether::Person', optional: true

    validates :action, inclusion: { in: ACTIONS }

    before_validation -> { self.platform = support_request.platform if support_request }

    def readonly?
      persisted?
    end
  end
end
