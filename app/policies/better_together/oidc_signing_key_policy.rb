# frozen_string_literal: true

module BetterTogether
  # A platform's managers see signing key status and rotate keys, per platform.
  # Nobody reads the private half, and no key is edited or deleted by hand.
  class OidcSigningKeyPolicy < ApplicationPolicy
    def index?
      platform_manager_for_target_platform?
    end

    def rotate?
      platform_manager_for_target_platform?
    end

    private

    def platform_manager_for_target_platform?
      platform = record.respond_to?(:platform) ? record.platform : nil
      return false unless agent.present? && platform.present?

      agent.permitted_to?('manage_platform', platform) ||
        agent.permitted_to?('manage_platform_settings', platform)
    end
  end
end
