# frozen_string_literal: true

module BetterTogether
  # Signed link that switches off one notice kind for one person on one platform, without signing in.
  class NoticeUnsubscribeToken
    PURPOSE = 'better_together/notice_unsubscribe'
    LIFETIME = 1.year

    Claim = Struct.new(:person, :kind, :platform, keyword_init: true)

    class << self
      def generate(person:, kind:, platform:)
        raise ArgumentError, "Unknown notice kind #{kind}" unless BetterTogether::NoticePreferences::KINDS.key?(kind.to_s)

        verifier.generate([person.id, kind.to_s, platform.id], expires_in: LIFETIME, purpose: PURPOSE)
      end

      # nil when the token is altered, expired, issued for another platform, or names a missing person.
      def read(token, platform:)
        person_id, kind, platform_id = verifier.verified(token.to_s, purpose: PURPOSE)
        return unless platform && platform_id == platform.id && BetterTogether::NoticePreferences::KINDS.key?(kind)

        person = BetterTogether::Person.find_by(id: person_id)
        person && Claim.new(person:, kind:, platform:)
      end

      private

      def verifier
        ActiveSupport::MessageVerifier.new(Rails.application.key_generator.generate_key(PURPOSE),
                                           url_safe: true, serializer: JSON)
      end
    end
  end
end
