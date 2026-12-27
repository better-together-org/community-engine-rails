# frozen_string_literal: true

module BetterTogether
  module Support
    # Mail to support@ a platform: an unconfirmed request and one confirmation, or nothing.
    # Attachments are not kept, as on the public form.
    class EmailIntake
      def initialize(platform:, mail:, sender:)
        @platform = platform
        @mail = mail
        @sender = sender
      end

      def call(body)
        return if refused?

        request = build_request
        intake = BetterTogether::Support::PublicIntake.new(request:, body: InboundText.message_body(body, mail, reply: false))
        return unless intake.valid?

        intake.call
        request if request.persisted?
      end

      private

      attr_reader :platform, :mail, :sender

      def refused?
        InboundText.automatic?(mail) || BetterTogether::InboundMailAuthentication.new(mail).hard_fail?
      end

      def build_request
        BetterTogether::SupportRequest.new(platform:, source: 'email', status: 'unconfirmed', category: 'other',
                                           subject:, **guest_attributes)
      end

      def subject
        mail.subject.to_s.strip.presence&.truncate(200) || I18n.t('better_together.support.email_subject')
      end

      def guest_attributes
        { guest_name: (sender.display_name.presence || sender.local).truncate(100), guest_email: sender.address,
          guest_locale: I18n.default_locale.to_s }
      end
    end
  end
end
