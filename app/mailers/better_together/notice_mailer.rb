# frozen_string_literal: true

module BetterTogether
  # Email for switchable notices: named sender, mailing address and one-click unsubscribe.
  class NoticeMailer < ApplicationMailer
    def notice
      event = params[:event]
      @recipient = params[:recipient]
      @platform = event.platform
      self.locale = @recipient.locale
      self.time_zone = @recipient.time_zone

      I18n.with_locale(locale) do
        assign_notice(event)
        set_unsubscribe_headers
        mail(to: @recipient.email, from: sender_address(event), subject: @title)
      end
    end

    private

    def assign_notice(event)
      @kind = event.kind
      @title = event.title(locale)
      @body = event.body(locale)
      @url = event.url
      @sender_name = event.sender_name
      @mailing_address = event.mailing_address
      @unsubscribe_url = unsubscribe_url
    end

    def unsubscribe_url
      token = BetterTogether::NoticeUnsubscribeToken.generate(person: @recipient, kind: @kind, platform: @platform)
      BetterTogether::Engine.routes.url_helpers.notice_unsubscribe_url(token:, **default_url_options)
    end

    def set_unsubscribe_headers
      headers['List-Unsubscribe'] = "<#{@unsubscribe_url}>"
      headers['List-Unsubscribe-Post'] = 'List-Unsubscribe=One-Click'
    end

    def sender_address(event)
      address = Mail::Address.new(self.class.default[:from]).address
      email_address_with_name(address, event.sender_name)
    end
  end
end
