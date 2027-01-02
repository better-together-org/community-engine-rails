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

    # The held item's page, only when this person may already open it.
    def url_for(person)
      page = held_page
      return unless page && person.user && Pundit.policy(person.user, page).show?

      BetterTogether::Engine.routes.url_helpers.polymorphic_path(page, locale: I18n.locale)
    end

    def build_message(notification)
      I18n.with_locale(locale_for_notification(notification)) { { title:, body:, url: url_for(notification.recipient) } }
    end

    notification_methods do
      delegate :title, :body, to: :event

      def url = event.url_for(recipient)
    end

    private

    # A reply or message is read on the page around it; an upload has none.
    def held_page
      case (item = record.reportable)
      when BetterTogether::Comment
        # An occurrence has no page of its own; its comments are read on the event's.
        item.commentable.is_a?(BetterTogether::EventOccurrence) ? item.commentable.event : item.commentable
      when BetterTogether::Message then item.conversation
      when BetterTogether::Upload then nil
      else item
      end
    end
  end
end
