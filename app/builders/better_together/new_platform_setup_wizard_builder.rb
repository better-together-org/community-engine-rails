# frozen_string_literal: true

module BetterTogether
  # Mints a fresh, platform-scoped Wizard + WizardStepDefinitions for a single
  # new-platform provisioning run. Unlike SetupWizardBuilder (a global
  # singleton seeded once for the host platform), this runs once per
  # provisioning attempt, at draft Platform creation time — see
  # NewPlatformSetupController#start.
  class NewPlatformSetupWizardBuilder
    IDENTIFIER = 'new_platform_setup'

    STEP_DEFINITIONS = [
      {
        name: 'Welcome',
        description: 'Choose a language and see what this wizard will set up.',
        identifier: 'welcome',
        step_number: 1,
        message: "Let's get your new platform set up."
      },
      {
        name: 'Platform Identity',
        description: 'Set the new platform\'s name, description, privacy, and time zone.',
        identifier: 'platform_identity',
        step_number: 2,
        form_class: '::BetterTogether::NewPlatformIdentityForm',
        message: 'Please configure the new platform\'s details below.'
      },
      {
        name: 'Domain',
        description: 'Optionally add a subdomain alias or custom domain for the new platform.',
        identifier: 'domain',
        step_number: 3,
        message: 'Platform details saved! You can add an extra domain now, or skip this step.'
      },
      {
        name: 'Steward Account',
        description: 'Create the first steward account for the new platform.',
        identifier: 'steward_account',
        step_number: 4,
        form_class: '::BetterTogether::NewPlatformStewardForm',
        message: 'Next, create the steward account for this platform.'
      },
      {
        name: 'Invite Members',
        description: 'Optionally invite the first members to join the new platform.',
        identifier: 'invite_members',
        step_number: 5,
        message: 'Steward account created! You can invite the first members now, or skip this step.'
      },
      {
        name: 'Storage',
        description: 'Choose where the new platform keeps its files.',
        identifier: 'storage',
        step_number: 6,
        message: 'Members step done! Choose where this platform keeps its files.'
      },
      {
        name: 'Seed Import',
        description: 'Optionally import a seed packet, such as an export from another host.',
        identifier: 'seed_import',
        step_number: 7,
        message: 'Storage chosen! You can import a seed packet now, or skip this step.'
      },
      {
        name: 'Review & Launch',
        description: 'Review everything you\'ve set up, then launch the new platform.',
        identifier: 'review_and_launch',
        step_number: 8,
        message: 'Almost there! Review your new platform\'s details below, then launch it.'
      }
    ].freeze

    class << self
      def build(platform:, success_path:, success_message:)
        wizard = build_wizard(platform:, success_path:, success_message:)
        # platform_id is explicitly set to the draft platform here (not left to
        # PlatformScoped's before_validation fallback, which would resolve to
        # Current.platform — the HOST platform during a normal request, not the
        # draft being provisioned). Every run mints WizardStepDefinition rows
        # with the same identifiers ("welcome", "platform_identity", etc.), so
        # without correct per-run platform scoping here, the second-ever
        # provisioning run would collide with the first's rows under the
        # platform-scoped unique index — see the accompanying migration
        # (20260719160000) for the index-side half of this fix and the
        # production-severity bug it corrects.
        STEP_DEFINITIONS.each { |attrs| wizard.wizard_step_definitions.create!(attrs.merge(platform_id: platform.id)) }
        wizard
      end

      private

      def build_wizard(platform:, success_path:, success_message:)
        ::BetterTogether::Wizard.create!(
          name: 'New Platform Setup Wizard',
          identifier: IDENTIFIER,
          description: 'Provisions a new tenant platform: identity, and first steward account.',
          platform:,
          protected: false,
          max_completions: 1,
          success_message:,
          success_path:
        )
      end
    end
  end
end
