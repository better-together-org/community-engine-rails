# frozen_string_literal: true

module BetterTogether
  # Email for support notices. It links to the thread and repeats nothing written in it.
  class SupportMailer < ApplicationMailer
    def update_notice
      @support_request = params[:support_request]
      @title_key = params[:title_key]
      address_to(params[:recipient])

      # The base mailer has already set the sender's locale; the recipient's applies here.
      I18n.with_locale(locale) do
        mail(to: @recipient.email, subject: t("better_together.support.notifications.#{@title_key}"))
      end
    end

    private

    def address_to(recipient)
      @recipient = recipient
      @platform = reading_platform
      self.locale = recipient.locale
      self.time_zone = recipient.time_zone
    end

    def reading_platform
      return @support_request.platform if @recipient.id == @support_request.requester_id

      @support_request.recipient_platform
    end
  end
end
