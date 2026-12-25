# frozen_string_literal: true

module BetterTogether
  # Email for support notices. It links to the thread and repeats nothing written in it.
  class SupportMailer < ApplicationMailer
    def update_notice
      @support_request = params[:support_request]
      @recipient = params[:recipient]
      @platform = reading_platform
      @title_key = params[:title_key]
      self.locale = @recipient.locale
      self.time_zone = @recipient.time_zone

      mail(to: @recipient.email, subject: t("better_together.support.notifications.#{@title_key}"))
    end

    private

    def reading_platform
      return @support_request.platform if @recipient.id == @support_request.requester_id

      @support_request.recipient_platform
    end
  end
end
