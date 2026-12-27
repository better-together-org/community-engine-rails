# frozen_string_literal: true

module BetterTogether
  module Support
    # Tells the person who asked that their request went to the operator, and when the operator
    # has finished. It says no more than that: they never see the operator's thread.
    class EscalationNotice
      def initialize(request)
        @request = request
      end

      def escalated
        tell('request_escalated')
      end

      def resolved
        tell('escalation_resolved')
      end

      private

      attr_reader :request

      def tell(key)
        request.messages.create!(kind: 'system', body: I18n.t("better_together.support.system.#{key}", locale:))
        return mail_guest(key) if request.from_guest?

        notify_member(key)
      end

      def locale
        request.requester&.locale.presence || request.guest_locale.presence || I18n.default_locale
      end

      def mail_guest(key)
        BetterTogether::SupportMailer.with(support_request: request, title_key: key).guest_update.deliver_later
      end

      def notify_member(key)
        return unless request.requester

        Current.set(platform: request.platform) do
          BetterTogether::SupportEscalationNotifier.with(record: request, support_request: request, key:)
                                                   .deliver_later([request.requester])
        end
      end
    end
  end
end
