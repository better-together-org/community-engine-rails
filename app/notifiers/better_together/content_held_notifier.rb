# frozen_string_literal: true

module BetterTogether
  # Tells a member, in the application, that something they posted is waiting for a reviewer.
  class ContentHeldNotifier < ApplicationNotifier
    deliver_by :action_cable, channel: 'BetterTogether::NotificationsChannel', message: :build_message,
                              queue: :notifications

    validates :record, presence: true

    def title
      I18n.with_locale(locale) { I18n.t('better_together.monitoring_rules.held_notice.title') }
    end

    def body
      I18n.with_locale(locale) { I18n.t('better_together.monitoring_rules.held_notice.body') }
    end

    def url
      nil
    end

    def build_message(notification)
      I18n.with_locale(locale_for_notification(notification)) { { title:, body:, url: } }
    end

    notification_methods do
      delegate :title, :body, :url, to: :event
    end
  end
end
