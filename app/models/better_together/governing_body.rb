# frozen_string_literal: true

module BetterTogether
  # A board or committee: a community whose members hold seats and offices, usually on behalf of the community it
  # governs. Its office roles carry no permissions; see GovernanceMandate for how each seat or office is held.
  class GoverningBody < Community
    include CommunitySubtype

    # The role that may change the body's records. It is given on the member screen only.
    RECORDS_KEEPER_ROLE = 'governing_body_records_keeper'

    belongs_to :governed_community, class_name: 'BetterTogether::Community', optional: true,
                                    inverse_of: :governing_bodies

    has_many :governance_meetings, class_name: 'BetterTogether::GovernanceMeeting', foreign_key: :body_id,
                                   inverse_of: :body, dependent: :destroy

    validate :governed_community_fits

    def self.extra_permitted_attributes
      super + %i[governed_community_id]
    end

    private

    def governed_community_fits
      return if governed_community.blank?

      fits = governed_community.id != id && !governed_community.is_a?(GoverningBody) &&
             governed_community.platform_id == platform_id
      errors.add(:governed_community, :invalid) unless fits
    end
  end
end
