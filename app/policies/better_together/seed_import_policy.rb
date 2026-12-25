# frozen_string_literal: true

module BetterTogether
  # A platform's seed imports: its own stewards, and whoever provisions it while it is still being set up.
  class SeedImportPolicy < PlatformRecordPolicy
    def show?
      user.present? && (platform_policy.update? || provisioning_operator?)
    end

    def create?
      show?
    end

    def update?
      show?
    end

    def destroy?
      show?
    end

    private

    def platform_policy
      PlatformPolicy.new(user, record.platform)
    end

    def provisioning_operator?
      wizard = Wizard.for_platform(record.platform).find_by(identifier: NewPlatformSetupWizardBuilder::IDENTIFIER)
      wizard.present? && !wizard.completed? && platform_policy.create?
    end

    # Imports are never listed across platforms.
    class Scope < PlatformRecordPolicy::Scope
      def resolve
        scope.none
      end
    end
  end
end
