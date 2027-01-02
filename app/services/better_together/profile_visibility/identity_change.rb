# frozen_string_literal: true

module BetterTogether
  module ProfileVisibility
    # A person choosing how their name appears to people who are not members.
    class IdentityChange
      Result = Struct.new(:error) do
        def success?
          error.nil?
        end
      end

      def self.call(...)
        new(...).call
      end

      def initialize(person:, actor:, disclosure:, anonymous_credits:, accept_agreement: false, context: {}) # rubocop:disable Metrics/ParameterLists
        @person = person
        @actor = actor
        @disclosure = disclosure.to_s
        @anonymous_credits = ActiveModel::Type::Boolean.new.cast(anonymous_credits) || false
        @accept_agreement = ActiveModel::Type::Boolean.new.cast(accept_agreement)
        @context = context
      end

      def call
        keep_credit_opt_out
        refusal = refusal_reason
        return Result.new(refusal) if refusal
        return Result.new(:invalid) unless save

        Rails.logger.info("[profile_identity] person=#{person.id} actor=#{actor.id} " \
                          "disclosure=#{disclosure} anonymous_credits=#{anonymous_credits}")
        Result.new
      end

      private

      attr_reader :person, :actor, :disclosure, :anonymous_credits, :accept_agreement, :context

      # With the feature off the opt-out is not offered, so hiding your name must not depend on it.
      def keep_credit_opt_out
        return if BetterTogether::PersonIdentity.protection_on?

        @anonymous_credits = anonymous_credits || person.anonymous_credits?
      end

      def refusal_reason
        return :not_allowed unless actor.present? && actor == person
        return :unknown_choice unless BetterTogether::Person.identity_disclosures.key?(disclosure)

        opening_refusal if opening?
      end

      # The gate and consent guard naming yourself only: hiding your name always works.
      def opening_refusal
        return :unavailable unless BetterTogether::PersonIdentity.protection_on?

        :agreement_required unless accept_agreement || ProfileVisibility.agreement_accepted?(person)
      end

      def opening?
        (disclosure == 'named' && !person.identity_disclosure_named?) ||
          (person.anonymous_credits? && !anonymous_credits)
      end

      def save
        person.transaction(requires_new: true) do
          record_acceptance if accept_agreement && opening? && !ProfileVisibility.agreement_accepted?(person)

          ::Current.set(agent: actor) do
            person.update(identity_disclosure: disclosure, anonymous_credits:)
          end || raise(ActiveRecord::Rollback)
        end || false
      end

      def record_acceptance
        BetterTogether::AgreementAcceptanceRecorder.record!(
          agreement: ProfileVisibility.agreement, participant: person,
          acceptance_method: 'agreement_review', context:
        )
      end
    end
  end
end
