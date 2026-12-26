# frozen_string_literal: true

module BetterTogether
  module Support
    # The person used their emailed link: the request opens and staff hear about it.
    class GuestConfirmation
      def self.call(request)
        BetterTogether::SupportRequest.transaction do
          request.update!(status: 'open', confirmed_at: Time.current)
          request.events.create!(action: 'confirmed')
        end
        BetterTogether::Support::Notifications.new(request).request_opened
      end
    end
  end
end
