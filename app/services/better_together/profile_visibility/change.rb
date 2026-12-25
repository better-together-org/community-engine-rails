# frozen_string_literal: true

module BetterTogether
  module ProfileVisibility
    # A person changing their own profile visibility. Staff lower visibility through the ordinary
    # update path; Person itself refuses anyone else opening a claimed profile.
    class Change
      # Levels a member may choose. `public` arrives with its own gate.
      CHOICES = %w[private community].freeze

      Result = Struct.new(:error) do
        def success?
          error.nil?
        end
      end

      def self.call(...)
        new(...).call
      end

      def initialize(person:, privacy:, actor:, accept_agreement: false, context: {})
        @person = person
        @privacy = privacy.to_s
        @actor = actor
        @accept_agreement = ActiveModel::Type::Boolean.new.cast(accept_agreement)
        @context = context
      end

      def call
        refusal = refusal_reason
        return Result.new(refusal) if refusal

        previous = person.privacy_in_database
        return Result.new(:invalid) unless save

        record_change(previous)
        Result.new
      end

      private

      attr_reader :person, :privacy, :actor, :accept_agreement, :context

      def refusal_reason
        return :not_allowed unless actor.present? && actor == person
        return :unknown_level unless CHOICES.include?(privacy)

        opening_refusal if opening?
      end

      # The gate and consent guard opening only: returning to private always works.
      def opening_refusal
        return :unavailable unless BetterTogether::FeatureGate.enabled?(FEATURE_KEY, actor:)

        :agreement_required if consent_missing?
      end

      def opening?
        ProfileVisibility.opening?(person.privacy_in_database, privacy)
      end

      def consent_missing?
        !accept_agreement && !ProfileVisibility.agreement_accepted?(person)
      end

      # The acceptance and the change stand or fall together.
      def save
        person.transaction(requires_new: true) do
          record_acceptance if record_acceptance?

          ::Current.set(agent: actor) { person.update(privacy:) } || raise(ActiveRecord::Rollback)
        end || false
      end

      # An acceptance already on record keeps its date: it is the evidence for the earlier opening.
      def record_acceptance?
        accept_agreement && opening? && !ProfileVisibility.agreement_accepted?(person)
      end

      def record_acceptance
        BetterTogether::AgreementAcceptanceRecorder.record!(
          agreement: ProfileVisibility.agreement, participant: person,
          acceptance_method: 'agreement_review', context:
        )
      end

      def record_change(previous)
        Rails.logger.info("[profile_visibility] person=#{person.id} actor=#{actor.id} from=#{previous} to=#{person.privacy}")
      end
    end
  end
end
