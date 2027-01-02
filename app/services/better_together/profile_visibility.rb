# frozen_string_literal: true

module BetterTogether
  # Who may see a claimed person's profile, and the consent needed to open it.
  module ProfileVisibility
    AGREEMENT_IDENTIFIER = 'profile_publishing_agreement'
    FEATURE_KEY = 'profile_visibility'
    PUBLIC_FEATURE_KEY = 'public_profiles'
    # From least to most open.
    LEVELS = %w[private community public].freeze

    def self.opening?(from, to)
      LEVELS.index(to.to_s).to_i > LEVELS.index(from.to_s).to_i
    end

    # Seeded with the other agreements; built on first use for hosts seeded before it existed.
    def self.agreement
      BetterTogether::Agreement.find_by(identifier: AGREEMENT_IDENTIFIER) || build_agreement
    end

    # A system seed in English: not the member's publication, nor in their locale.
    def self.build_agreement
      BetterTogether::PublicVisibilityGate.as_system do
        I18n.with_locale(:en) { BetterTogether::AgreementBuilder.build_profile_publishing_agreement }
      end
    rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
      # Another request built it first; anything else is a real error.
      BetterTogether::Agreement.find_by(identifier: AGREEMENT_IDENTIFIER) || raise
    end

    # The levels a person may choose now; `public` has its own gate.
    def self.choices_for(person)
      return LEVELS if BetterTogether::FeatureGate.enabled?(PUBLIC_FEATURE_KEY, actor: person)

      LEVELS - ['public']
    end

    # A private platform keeps a public profile to members and to people it has invited.
    def self.capped?(level)
      level.to_s == 'public' && ::Current.platform.present? && !::Current.platform.privacy_public?
    end

    # Translation key for what a level means on this platform.
    def self.wording_for(level)
      capped?(level) ? "#{level}_capped" : level.to_s
    end

    # What the settings screen offers: the choices, only the way back to private, or nothing.
    def self.panel_for(person)
      return :choose if BetterTogether::FeatureGate.enabled?(FEATURE_KEY, actor: person)

      :revert_only if person.privacy != 'private' && agreed_before?(person)
    end

    # Any acceptance, current or since superseded: they used this feature, so keep their way back.
    def self.agreed_before?(person)
      BetterTogether::AgreementParticipant.joins(:agreement).exists?(
        participant: person, better_together_agreements: { identifier: AGREEMENT_IDENTIFIER }
      )
    end

    def self.agreement_accepted?(person)
      BetterTogether::ChecksRequiredAgreements.accepted_agreement?(person, identifier: AGREEMENT_IDENTIFIER)
    end
  end
end
