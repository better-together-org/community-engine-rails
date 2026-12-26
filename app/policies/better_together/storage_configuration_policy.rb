# frozen_string_literal: true

module BetterTogether
  # Policy for StorageConfiguration — only platform managers may manage storage configs.
  class StorageConfigurationPolicy < ApplicationPolicy
    include ProvisioningOperator

    def index?
      platform_manager?
    end

    def show?
      platform_manager?
    end

    def new?
      platform_manager?
    end

    def create?
      platform_manager?
    end

    def edit?
      platform_manager?
    end

    def update?
      platform_manager?
    end

    def destroy?
      platform_manager?
    end

    def activate?
      platform_manager?
    end

    def test_connection?
      platform_manager?
    end

    # Choosing a platform's storage in the setup wizard. Once setup is finished only that platform's managers may.
    def provision?
      return false unless user.present? && target_platform.present?

      platform_manager? || provisioning_operator?(target_platform)
    end

    # Stored credentials are never listed across platforms; screens read one platform's own configurations.
    class Scope < ApplicationPolicy::Scope
      def resolve
        scope.none
      end
    end

    private

    def target_platform
      record.respond_to?(:platform) ? record.platform : nil
    end

    def platform_manager?
      return false unless agent.present? && target_platform.present?

      agent.permitted_to?('manage_platform', target_platform) || agent.permitted_to?('manage_platform_settings', target_platform)
    end
  end
end
