# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # A member's agreement to one named third-party service checking what they have shared. Off until given,
    # recorded with the agreements system, and for that service only.
    module Consent
      IDENTIFIER = 'third_party_scanning_consent'

      def self.given?(person_id, platform, provider_name)
        return false unless person_id && platform

        acceptances(person_id, platform).accepted.where(named(provider_name)).any?(&:current_for_agreement?)
      end

      def self.named(provider_name)
        context = BetterTogether::AgreementParticipant.arel_table[:audit_context]
        Arel::Nodes::InfixOperation.new('->>', context, Arel::Nodes.build_quoted('provider')).eq(provider_name)
      end
      private_class_method :named

      def self.give!(person, platform, provider_name)
        BetterTogether::AgreementAcceptanceRecorder.record!(
          agreement: agreement_for(platform), participant: person, acceptance_method: 'agreement_review',
          context: { provider: provider_name, history: history_of(person, platform) }
        )
      end

      # The acceptance is one record, so what it said before is kept inside it.
      def self.history_of(person, platform)
        previous = acceptances(person.id, platform).first
        return [] unless previous

        earlier = Array(previous.audit_context['history'])
        earlier + [{ 'provider' => previous.audit_context['provider'], 'accepted_at' => previous.accepted_at&.iso8601,
                     'withdrawn_at' => previous.withdrawn_at&.iso8601 }]
      end

      def self.withdraw!(person, platform)
        acceptances(person.id, platform).accepted.find_each { |given| given.update!(withdrawn_at: Time.current) }
      end

      def self.agreement_for(platform)
        BetterTogether::Agreement.find_by(platform_id: platform.id, identifier: IDENTIFIER) ||
          BetterTogether::Agreement.create!(
            platform:, identifier: IDENTIFIER, privacy: 'private', protected: true,
            title: I18n.t('better_together.content_checks.agreement.title'),
            description: I18n.t('better_together.content_checks.agreement.description')
          )
      end

      def self.acceptances(person_id, platform)
        agreements = BetterTogether::Agreement.where(platform_id: platform.id, identifier: IDENTIFIER)
        BetterTogether::AgreementParticipant.where(agreement_id: agreements.select(:id), participant_id: person_id,
                                                   participant_type: 'BetterTogether::Person')
      end
      private_class_method :acceptances, :history_of
    end
  end
end
