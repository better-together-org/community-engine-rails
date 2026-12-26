# frozen_string_literal: true

module BetterTogether
  # One notifier for every switchable notice (outage, security, updates, announcements, followed).
  #
  #   NoticeNotifier.with(kind: 'outage', platform:, subject: { 'en' => '...' }, body: { 'en' => '...' })
  #                 .deliver_later(people)
  #
  # People who switched the kind off get nothing. Email also needs notify_by_email and a mailing address
  # on the sender, so no notice email ever leaves without one.
  class NoticeNotifier < ApplicationNotifier
    deliver_by :action_cable, channel: 'BetterTogether::NotificationsChannel', message: :build_message,
                              queue: :notifications
    deliver_by :email, mailer: 'BetterTogether::NoticeMailer', method: :notice, params: :email_params,
                       queue: :mailers do |config|
      # Rechecked when the queued job runs, so unsubscribing also stops mail already waiting.
      config.if = -> { recipient_has_email? && recipient.notice_enabled?(event.kind) && event.mailable? }
    end

    required_params :kind, :platform, :subject, :body

    def deliver(recipients = nil, **)
      allowed = Array.wrap(recipients || evaluate_recipients).select { |r| r.try(:notice_enabled?, params[:kind]) }
      return self if allowed.empty?

      # The notifications list only shows entries with a record.
      self.record ||= community || platform
      super(allowed, **)
    end
    alias deliver_later deliver

    def kind = params[:kind].to_s

    def platform = params[:platform]

    # The community the notice speaks for, or nil for a platform notice.
    def community = params[:community]

    def title(for_locale = locale) = localized(params[:subject], for_locale)

    def body(for_locale = locale) = localized(params[:body], for_locale)

    def url = params[:url].presence

    def sender_name
      community&.name || platform.name
    end

    def mailing_address
      [community, platform.primary_community].compact.filter_map(&:notice_mailing_address).first
    end

    def mailable?
      mailing_address.present?
    end

    def build_message(notification)
      for_locale = locale_for_notification(notification)
      {
        title: toast_text(title(for_locale)),
        body: toast_text(body(for_locale).truncate(140)),
        # The browser shows a live notice only when this is present and not part of the current address.
        identifier: url || "notice-#{notification.event_id}",
        url: url&.gsub('"', '%22'),
        unread_count: notification.recipient.notifications.unread.count
      }
    end

    def email_params(notification)
      { event: self, recipient: notification.recipient }
    end

    notification_methods do
      delegate :title, :body, :url, :email_params, to: :event
    end

    private

    # The live notice script inserts this text as HTML, so it must not be able to form tags.
    def toast_text(text)
      text.tr('<>', '‹›')
    end

    def resolved_platform_id
      platform.id
    end

    # A plain string, or { locale => text } falling back to the default locale.
    def localized(value, for_locale)
      return value.to_s unless value.is_a?(Hash)

      texts = value.stringify_keys
      (texts[for_locale.to_s].presence || texts[I18n.default_locale.to_s].presence || texts.values.compact_blank.first).to_s
    end
  end
end
