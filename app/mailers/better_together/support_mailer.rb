# frozen_string_literal: true

module BetterTogether
  # Email for support notices. It links to the thread and repeats nothing written in it.
  class SupportMailer < ApplicationMailer
    def update_notice
      @support_request = params[:support_request]
      @title_key = params[:title_key]
      address_to(params[:recipient])

      # The base mailer has already set the sender's locale; the recipient's applies here.
      reply_by_email(recipient: @recipient)

      I18n.with_locale(locale) do
        mail(to: @recipient.email, subject: t("better_together.support.notifications.#{@title_key}"))
      end
    end

    # To a person without an account. Neither email repeats anything that was typed, so the
    # form cannot be used to send text to someone else's inbox.
    def confirmation
      mail_guest('confirm_subject')
    end

    def guest_update
      @support_request = params[:support_request]
      @platform = @support_request.platform
      reply_by_email
      mail_guest(params[:title_key] || 'staff_replied')
    end

    private

    # An answer to this email joins the thread, where the platform receives mail.
    def reply_by_email(recipient: nil)
      domain = @platform&.primary_platform_domain&.hostname
      return unless domain.present? && @platform.allow_inbound_mail? && !@support_request.status_closed?

      token = BetterTogether::InboundEmailReplyToken.for_support!(@support_request, platform: @platform, recipient:)
      headers['Reply-To'] = token.reply_address(domain)
    end

    def mail_guest(title_key)
      @support_request = params[:support_request]
      @platform = @support_request.platform
      @title_key = title_key
      self.locale = @support_request.guest_locale.presence || I18n.default_locale

      I18n.with_locale(locale) do
        @link = better_together.support_guest_request_url(token: guest_token, locale: I18n.locale)
        mail(to: @support_request.guest_email, subject: t("better_together.support.notifications.#{title_key}"))
      end
    end

    def guest_token
      @support_request.generate_token_for(:guest_access)
    end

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
