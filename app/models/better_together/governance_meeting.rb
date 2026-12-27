# frozen_string_literal: true

module BetterTogether
  # A meeting of a governing body, recorded on an event. Attendance is a head count compared with quorum; nobody's
  # presence is recorded. Its agenda and minutes are pages, so who may read them is decided by the page.
  class GovernanceMeeting < PlatformRecord
    KINDS = %w[annual special board].freeze
    LINKS = %i[event agenda_page minutes_page].freeze

    belongs_to :body, class_name: 'BetterTogether::GoverningBody', inverse_of: :governance_meetings
    belongs_to :event, class_name: 'BetterTogether::Event', optional: true
    belongs_to :agenda_page, class_name: 'BetterTogether::Page', optional: true
    belongs_to :minutes_page, class_name: 'BetterTogether::Page', optional: true

    before_validation :copy_date_from_event

    validates :kind, inclusion: { in: KINDS }
    MAXIMUM_HEAD_COUNT = 1_000_000

    # One meeting of a kind per day: that is how an imported record is recognised.
    validates :held_on, presence: true, uniqueness: { scope: %i[body_id kind] }
    # Someone recording a meeting names its event; a loaded history may have lost it.
    validates :event, presence: true, on: :recording
    validates :event_id, uniqueness: { scope: :body_id }, allow_nil: true
    validates :attendance_count, :quorum_required,
              numericality: { only_integer: true, greater_than_or_equal_to: 0,
                              less_than_or_equal_to: MAXIMUM_HEAD_COUNT }, allow_nil: true
    validate :links_on_the_same_platform

    scope :latest_first, -> { order(held_on: :desc, created_at: :desc) }

    def self.extra_permitted_attributes
      super + %i[kind event_id agenda_page_id minutes_page_id notice_sent_on attendance_count quorum_required]
    end

    # :met or :missed once both numbers are known, otherwise :unknown. A missed quorum is shown, never enforced.
    def quorum_outcome
      return :unknown if attendance_count.nil? || quorum_required.nil?

      attendance_count >= quorum_required ? :met : :missed
    end

    private

    def copy_date_from_event
      return unless event&.starts_at && (held_on.blank? || (persisted? && event_id_changed? && !held_on_changed?))

      self.held_on = event.starts_at.in_time_zone(event.timezone).to_date
    end

    def links_on_the_same_platform
      LINKS.each do |link|
        linked = public_send(link)
        errors.add(link, :invalid) if linked && linked.platform_id != platform_id
      end
    end

    def assign_current_platform_if_available
      self.platform_id ||= body&.platform_id
      super
    end
  end
end
