# frozen_string_literal: true

module BetterTogether
  # The terms of an agreement between participants
  class AgreementTerm < PlatformRecord
    include Identifier
    include PlatformFromParent
    include Positioned
    include Protected

    belongs_to :agreement, class_name: 'BetterTogether::Agreement'
    platform_from :agreement

    translates :summary, type: :text
    translates :content, backend: :action_text

    after_commit -> { BetterTogether::Billing::Subscriptions::OutstandingTerms.agreement_changed(agreement_id) }
  end
end
