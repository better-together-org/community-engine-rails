# frozen_string_literal: true

module BetterTogether
  # One person's choice to follow or mute a post, a category within a community, or a community's
  # announcements. Stopping keeps a muted row, so posting or replying does not start it again.
  class Follow < PlatformRecord
    STATES = %w[following muted].freeze

    belongs_to :person, class_name: 'BetterTogether::Person'
    belongs_to :followable, polymorphic: true
    belongs_to :community, class_name: 'BetterTogether::Community', optional: true

    attribute :state, :string, default: 'following'

    validates :state, inclusion: { in: STATES }
    validates :followable_type, inclusion: { in: ->(_follow) { BetterTogether::Followable.type_names } }
    validates :person_id, uniqueness: { scope: %i[platform_id followable_type followable_id community_id] }
    validate :community_only_for_categories
    validate :target_on_platform

    scope :following, -> { where(state: 'following') }
    scope :muted, -> { where(state: 'muted') }
    scope :of, lambda { |followable, community: nil|
      where(followable_type: followable.class.base_class.name, followable_id: followable.id, community_id: community&.id)
    }

    STATES.each do |name|
      define_method(:"#{name}?") { state == name }
    end

    # Starts following unless the person already made a choice about this target.
    def self.watch!(person, post)
      return unless person.is_a?(BetterTogether::Person)

      scope = where(platform_id: post.platform_id, person_id: person.id).of(post)
      # A savepoint, so losing a race does not abort the transaction the reply was saved in.
      scope.first || transaction(requires_new: true) { create!(platform_id: post.platform_id, person:, followable: post) }
    rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
      scope.first
    end

    def category?
      followable.is_a?(BetterTogether::Category)
    end

    private

    def community_only_for_categories
      return errors.add(:community, :blank) if category? && community.nil?

      errors.add(:community, :present) if !category? && community
    end

    def target_on_platform
      [followable, community].compact.each do |target|
        next if target.try(:platform_id).nil? || target.platform_id == platform_id

        errors.add(:base, :invalid)
      end
    end
  end
end
