# frozen_string_literal: true

module BetterTogether
  # One thing a platform's safety reviewers want to hear about: a word, a phrase or a link domain.
  # Values are matched literally; there are no patterns to write.
  class MonitoringRule < PlatformRecord
    KINDS = %w[term phrase link_domain].freeze
    CATEGORIES = %w[spam_or_scam harassment hate_speech discrimination fraud other].freeze
    SEVERITIES = %w[low high].freeze
    DOMAIN = /\A[\p{Alnum}-]+(\.[\p{Alnum}-]+)+\z/

    enum :kind, KINDS.index_with(&:itself), prefix: true
    enum :severity, SEVERITIES.index_with(&:itself), prefix: true

    before_validation :normalize_value

    validates :kind, inclusion: { in: KINDS }
    validates :severity, inclusion: { in: SEVERITIES }
    validates :category, inclusion: { in: CATEGORIES }
    validates :value, presence: true, length: { in: 2..200 },
                      uniqueness: { scope: %i[platform_id kind], case_sensitive: false }
    validates :value, format: { with: DOMAIN }, if: :kind_link_domain?, allow_blank: true

    scope :active, -> { where(active: true) }

    def self.permitted_attributes
      %i[kind value category severity active]
    end

    def to_s
      value
    end

    private

    def normalize_value
      self.value = value.to_s.strip.downcase.squish.presence
      return unless kind_link_domain? && value

      self.value = value.sub(%r{\A[a-z]+://}, '').sub(/\Awww\./, '').split(%r{[/?#:]}).first
    end
  end
end
