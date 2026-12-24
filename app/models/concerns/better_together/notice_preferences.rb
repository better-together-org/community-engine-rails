# frozen_string_literal: true

module BetterTogether
  # Per-kind notice switches kept in notification_preferences. All default to on.
  # A switched-off kind stops email and in-app; notify_by_email still stops all email.
  module NoticePreferences
    extend ActiveSupport::Concern

    KINDS = {
      'outage' => :notify_on_outages,
      'security' => :notify_on_security,
      'platform_update' => :notify_on_platform_updates,
      'community_announcement' => :notify_on_community_announcements,
      'followed' => :notify_on_followed
    }.freeze

    ATTRIBUTES = KINDS.values.freeze

    included do
      store_attributes :notification_preferences do
        ATTRIBUTES.each { |attribute| send(attribute, Virtus::Attribute::Boolean, default: true) }
      end

      ATTRIBUTES.each do |attribute|
        define_method(:"#{attribute}=") do |value|
          self.notification_preferences = (notification_preferences || {}).merge(
            attribute.to_s => ActiveModel::Type::Boolean.new.cast(value)
          )
        end
      end
    end

    # Writes the preference alone, so a record that fails an unrelated validation can still opt out.
    def switch_off_notice!(kind)
      preferences = (notification_preferences || {}).merge(KINDS.fetch(kind.to_s).to_s => false)
      update_columns(notification_preferences: preferences, updated_at: Time.current) # rubocop:disable Rails/SkipsModelValidations
    end

    def notice_enabled?(kind)
      notification_preferences.to_h.fetch(KINDS.fetch(kind.to_s).to_s, true) != false
    end
  end
end
