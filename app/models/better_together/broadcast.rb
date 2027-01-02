# frozen_string_literal: true

module BetterTogether
  # A message a platform or community sends to its members, delivered once through NoticeNotifier.
  class Broadcast < PlatformRecord
    include Reportable
    include Translatable

    PLATFORM_KINDS = %w[outage security platform_update].freeze
    COMMUNITY_KINDS = %w[community_announcement].freeze
    KINDS = (PLATFORM_KINDS + COMMUNITY_KINDS).freeze
    STATUSES = %w[draft scheduled sending sent canceled].freeze
    AUDIENCE_KEYS = %w[community_ids person_ids].freeze

    translates :subject, type: :string
    translates :body, type: :text

    belongs_to :community, class_name: 'BetterTogether::Community', optional: true
    belongs_to :sender, class_name: 'BetterTogether::Person'
    belongs_to :sent_by, class_name: 'BetterTogether::Person', optional: true
    has_many :noticed_events, as: :record, class_name: 'Noticed::Event', dependent: :destroy

    attribute :status, :string, default: 'draft'

    # Set by BroadcastPicker when the sender asked for someone they may not pick.
    attr_accessor :unreachable_picks

    validates :subject, :body, presence: true
    validates :kind, inclusion: { in: ->(broadcast) { broadcast.community ? COMMUNITY_KINDS : PLATFORM_KINDS } }
    validates :status, inclusion: { in: STATUSES }
    validate :community_belongs_to_platform
    validate :picks_reachable

    before_validation :normalize_audience

    scope :newest_first, -> { order(created_at: :desc) }

    STATUSES.each do |name|
      define_method(:"#{name}?") { status == name }
    end

    # Not yet handed to delivery, so it can still be changed, sent or scheduled.
    def open? = draft? || scheduled?

    def due?
      sending? || (scheduled? && scheduled_at.present? && scheduled_at <= Time.current)
    end

    # The Reportable pipeline uses the creator to refuse reports about one's own content.
    def creator = sender

    def audience_ids(key)
      Array(audience.to_h[key.to_s])
    end

    def platform_communities
      BetterTogether::Community.where(platform_id:)
    end

    def recipients
      BroadcastAudience.new(self).people
    end

    # Public postal address the notice emails carry; nothing is sent without one.
    def mailing_address
      return unless platform

      [community, platform.primary_community].compact.filter_map(&:notice_mailing_address).first
    end

    def localized_texts(attribute)
      I18n.available_locales.to_h do |locale|
        [locale.to_s, public_send(attribute, locale:, fallback: false).to_s]
      end.compact_blank
    end

    def url
      path = BetterTogether::Engine.routes.url_helpers.broadcast_path(self, locale: I18n.default_locale)
      "#{platform.resolved_host_url.to_s.chomp('/')}#{path}"
    end

    # The notice this broadcast is delivered (or test-sent) as.
    def notifier
      BetterTogether::NoticeNotifier.with(
        record: self, kind:, platform:, community:, url:,
        subject: localized_texts(:subject), body: localized_texts(:body)
      )
    end

    def to_s = subject.to_s

    # Names this record in reports and content action menus.
    def title = subject.to_s

    private

    def community_belongs_to_platform
      return unless community&.platform_id && community.platform_id != platform_id

      errors.add(:community, :invalid)
    end

    def picks_reachable
      errors.add(:base, I18n.t('better_together.broadcasts.refused.audience')) if unreachable_picks
    end

    def normalize_audience
      keys = community ? %w[person_ids] : AUDIENCE_KEYS
      self.audience = keys.index_with { |key| audience_ids(key).compact_blank.uniq }.compact_blank
    end
  end
end
