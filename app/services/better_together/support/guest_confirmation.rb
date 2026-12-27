# frozen_string_literal: true

module BetterTogether
  module Support
    # The person used their emailed link: the request opens and staff hear about it.
    class GuestConfirmation
      def self.call(request)
        # Locked so two presses of the button open the request, and tell staff, only once.
        confirmed = request.with_lock do
          next false unless request.status_unconfirmed?

          request.update!(status: 'open', confirmed_at: Time.current)
          request.events.create!(action: 'confirmed')
          true
        end
        BetterTogether::Support::Notifications.new(request).request_opened if confirmed
      end
    end
  end
end
