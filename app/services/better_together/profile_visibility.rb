# frozen_string_literal: true

module BetterTogether
  # Who may see a claimed person's profile, and the consent needed to open it.
  module ProfileVisibility
    AGREEMENT_IDENTIFIER = 'profile_publishing_agreement'
    FEATURE_KEY = 'profile_visibility'
    # From least to most open.
    LEVELS = %w[private community public].freeze

    def self.opening?(from, to)
      LEVELS.index(to.to_s).to_i > LEVELS.index(from.to_s).to_i
    end

    # Seeded with the other agreements; built on first use for hosts seeded before it existed.
    def self.agreement
      BetterTogether::Agreement.find_by(identifier: AGREEMENT_IDENTIFIER) ||
        BetterTogether::AgreementBuilder.build_profile_publishing_agreement
    end

    def self.agreement_accepted?(person)
      BetterTogether::ChecksRequiredAgreements.accepted_agreement?(person, identifier: AGREEMENT_IDENTIFIER)
    end
  end
end
