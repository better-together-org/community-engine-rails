# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # A configured alert feed. provider_key selects the adapter from HazardAlerts::Registry;
    # config carries that adapter's settings.
    class Source < ApplicationRecord
      ERROR_LIMIT = 2000

      # Not validated with the source, so one unusable alert cannot stop its failure being recorded.
      has_many :alerts, class_name: 'BetterTogether::HazardAlerts::Alert',
                        dependent: :destroy, inverse_of: :source, validate: false
      has_many :coverages, class_name: 'BetterTogether::HazardAlerts::Coverage',
                           dependent: :destroy, inverse_of: :source

      validates :identifier, presence: true, uniqueness: true, length: { maximum: 100 }
      validates :provider_key, presence: true
      # Only on change, so a source whose provider was removed can still record errors and be switched off.
      validate :provider_key_registered, if: :will_save_change_to_provider_key?

      validate :provider_accepts_config, if: -> { will_save_change_to_config? || will_save_change_to_provider_key? }

      scope :enabled, -> { where(enabled: true) }

      def self.extra_permitted_attributes
        super + %i[identifier provider_key enabled]
      end

      def provider
        Registry.build(provider_key, config)
      end

      # What stewards read instead of the seed identifier. When another source reads
      # the same, the identifier is added so the two can be told apart.
      def display_name
        name = provider_name
        return identifier if name.blank?

        twin = self.class.where(provider_key:).where.not(id:).any? { |other| other.provider_name == name }
        twin ? "#{name} · #{identifier}" : name
      end

      def provider_name
        provider.display_name if Registry.registered?(provider_key)
      end

      def fresh?(now: Time.current)
        last_success_at.present? && last_success_at > now - STALE_AFTER
      end

      def record_success!(now: Time.current)
        update!(last_success_at: now, last_error: nil, last_error_at: nil)
      end

      # Reloads first: a steward may have changed the source while the feed was being fetched.
      def record_error!(message, now: Time.current)
        reload.update!(last_error: message.to_s.truncate(ERROR_LIMIT), last_error_at: now)
      end

      private

      def provider_key_registered
        return if provider_key.blank? || Registry.registered?(provider_key)

        errors.add(:provider_key, :inclusion)
      end

      def provider_accepts_config
        return unless Registry.registered?(provider_key)

        problem = provider.config_error
        errors.add(:config, problem) if problem
      end
    end
  end
end
