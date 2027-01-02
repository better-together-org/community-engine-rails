# frozen_string_literal: true

module BetterTogether
  # Shared delivery for support notices: a title and a link, never the text of the request.
  class SupportNotifier < ApplicationNotifier
    deliver_by :action_cable, channel: 'BetterTogether::NotificationsChannel', message: :build_message,
                              queue: :notifications
    deliver_by :email, mailer: 'BetterTogether::SupportMailer', method: :update_notice, params: :email_params,
                       queue: :mailers do |config|
      config.if = -> { recipient_has_email? }
    end

    required_param :support_request

    validates :record, presence: true

    def support_request
      params[:support_request] || record
    end

    def title
      I18n.t("better_together.support.notifications.#{title_key}")
    end

    def body
      I18n.t('better_together.support.notifications.body')
    end

    # The notification partial asks the event for its link.
    def url = request_path

    def build_message(notification)
      I18n.with_locale(locale_for_notification(notification)) { { title:, body:, url: request_path } }
    end

    def email_params(notification)
      { support_request:, recipient: notification.recipient, title_key: }
    end

    def request_path
      BetterTogether::Engine.routes.url_helpers.support_request_path(support_request, locale:)
    end

    notification_methods do
      delegate :support_request, :title, :body, :request_path, :url, :email_params, to: :event
    end
  end
end
