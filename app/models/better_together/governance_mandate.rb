# frozen_string_literal: true

module BetterTogether
  # How a seat or office on a governing body is held: elected, acclaimed, appointed, ex officio or as a member.
  # Holding one grants nothing; permissions still come from the membership's role.
  class GovernanceMandate < PlatformRecord
    KINDS = %w[elected acclaimed appointed ex_officio member].freeze
    END_REASONS = %w[term_ended resigned removed retired defeated died replaced dissolved].freeze
    DATE_PRECISIONS = %w[day month year].freeze

    belongs_to :membership, class_name: 'BetterTogether::PersonCommunityMembership', inverse_of: :governance_mandate
    belongs_to :seat, polymorphic: true, optional: true
    belongs_to :conferred_by, polymorphic: true, optional: true

    validates :kind, inclusion: { in: KINDS }
    validates :end_reason, inclusion: { in: END_REASONS }, allow_blank: true
    validates :start_precision, :end_precision, inclusion: { in: DATE_PRECISIONS }
    validates :membership_id, uniqueness: true

    # Only listed holders appear on public rosters.
    scope :listed, -> { where(listed: true) }

    def self.extra_permitted_attributes
      super + %i[kind title end_reason start_precision end_precision listed]
    end

    private

    def assign_current_platform_if_available
      self.platform_id ||= membership&.platform_id
      super
    end
  end
end
