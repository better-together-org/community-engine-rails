# frozen_string_literal: true

module BetterTogether
  # The host operator setting up a platform: allowed only until its setup wizard is finished.
  module ProvisioningOperator
    private

    def provisioning_operator?(platform)
      wizard = ::BetterTogether::Wizard.for_platform(platform)
                                       .find_by(identifier: ::BetterTogether::NewPlatformSetupWizardBuilder::IDENTIFIER)
      wizard.present? && !wizard.completed? && ::BetterTogether::PlatformPolicy.new(user, platform).create?
    end
  end
end
