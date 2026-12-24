# frozen_string_literal: true

module BetterTogether
  # Connects a governed contributor to an authorable record with explicit role metadata.
  class Authorship < PlatformRecord # rubocop:disable Metrics/ClassLength
    include Positioned
    include BetterTogether::Creatable

    AUTHOR_ROLE = 'author'
    EDITOR_ROLE = 'editor'
    REVIEWER_ROLE = 'reviewer'
    TRANSLATOR_ROLE = 'translator'
    IDEA_SOURCE_ROLE = 'idea_source'
    MODERATOR_ROLE = 'moderator'
    PHOTOGRAPHER_ROLE = 'photographer'
    ARTIST_ROLE = 'artist'
    COVER_ARTIST_ROLE = 'cover_artist'
    EXCHANGE_INITIATOR_ROLE = 'exchange_initiator'
    EXCHANGE_PARTICIPANT_ROLE = 'exchange_participant'

    CONTENT_CONTRIBUTION = 'content'
    CODE_CONTRIBUTION = 'code'
    DOCUMENTATION_CONTRIBUTION = 'documentation'
    FINANCIAL_CONTRIBUTION = 'financial'
    GOVERNANCE_CONTRIBUTION = 'governance'
    OPERATIONS_CONTRIBUTION = 'operations'
    COMMUNITY_EXCHANGE_CONTRIBUTION = 'community_exchange'
    RESEARCH_CONTRIBUTION = 'research'

    # Set by seed planting: credits carried from elsewhere must not notify the people named.
    attr_accessor :skip_notifications

    # Per-request creator context for assigning creator_id during author adds
    thread_mattr_accessor :creator_context_id

    PAGES_FORMAT = /\A[0-9ivxlcdm ,\-\u2013]*\z/i

    # prepend: the record's platform wins over the request's platform that PlatformScoped would assign.
    before_validation :assign_platform_from_authorable, on: :create, prepend: true
    before_validation :assign_creator_from_context, on: :create
    before_validation :normalize_role_and_contribution_type

    # Set creator context for any authorship creations within the block
    def self.with_creator(person)
      previous = creator_context_id
      self.creator_context_id = person&.id
      yield
    ensure
      self.creator_context_id = previous
    end

    AUTHOR_TYPES = [
      'BetterTogether::Person',
      'BetterTogether::Robot'
    ].freeze

    belongs_to :author,
               polymorphic: true
    belongs_to :authorable,
               polymorphic: true

    validates :author_type, inclusion: { in: AUTHOR_TYPES }
    # A form row with nobody picked must be a form error, not a database one.
    validates :author_id, presence: true
    alias contributor author
    alias contributable authorable

    scope :for_role, ->(role) { where(role: role.to_s) }
    scope :for_contribution_type, ->(contribution_type) { where(contribution_type: contribution_type.to_s) }
    scope :authors, -> { for_role(AUTHOR_ROLE) }

    def self.permitted_attributes(id: false, destroy: false)
      super + %i[
        author_id
        author_type
        role
        contribution_type
        position
        pages
      ]
    end

    validates :role, presence: true, format: { with: /\A[a-z0-9_]+\z/ }
    validates :contribution_type, presence: true, format: { with: /\A[a-z0-9_]+\z/ }
    validate :credit_not_already_held, if: :credit_identity_changed?
    validates :pages, length: { maximum: 50 }, format: { with: PAGES_FORMAT }, allow_blank: true,
                      if: :details_changed?
    validate :platform_matches_authorable,
             if: -> { new_record? || platform_id_changed? || authorable_id_changed? || authorable_type_changed? }

    # Notify authors when they are added to or removed from a Page
    after_commit :notify_added_to_page, on: :create
    after_commit :notify_removed_from_page, on: :destroy

    # Where in the work the credited contribution appears, such as "12-15".
    def pages
      details&.fetch('pages', nil)
    end

    def pages=(value)
      self.details = (details || {}).except('pages').merge({ 'pages' => value.to_s.strip.presence }.compact)
    end

    def author_role?
      role == AUTHOR_ROLE
    end

    def common_role?
      common_roles.include?(role)
    end

    def common_roles
      [
        AUTHOR_ROLE,
        EDITOR_ROLE,
        REVIEWER_ROLE,
        TRANSLATOR_ROLE,
        IDEA_SOURCE_ROLE,
        MODERATOR_ROLE,
        EXCHANGE_INITIATOR_ROLE,
        EXCHANGE_PARTICIPANT_ROLE
      ]
    end

    protected

    def credit_identity_changed?
      new_record? || %w[author_id author_type role contribution_type authorable_id authorable_type].any? do |name|
        attribute_changed?(name)
      end
    end

    private

    def credit_not_already_held
      return if author_id.blank?

      held = self.class.where(same_credit_conditions).where.not(id: [id, *replaced_credit_ids].compact)
      errors.add(:author_id, :already_credited) if held.exists?
    end

    def same_credit_conditions
      { author_id:, author_type:, authorable_type:, authorable_id:, role:, contribution_type: }
    end

    # Saved credits that the same form save removes or rewrites; their stored values no longer count.
    # The record itself checks the submitted rows against each other.
    def replaced_credit_ids
      return [] unless association(:authorable).loaded? && authorable.respond_to?(:contributions)

      authorable.association(:contributions).target
                .select { |row| row.persisted? && (row.marked_for_destruction? || row.credit_identity_changed?) }
                .map(&:id)
    end

    def authorable_platform_id
      authorable.platform_id if authorable.respond_to?(:platform_id)
    end

    def assign_platform_from_authorable
      self.platform_id ||= authorable_platform_id
    end

    def platform_matches_authorable
      expected = authorable_platform_id
      return if expected.blank? || platform_id.blank? || platform_id == expected

      errors.add(:platform, :not_the_record_platform)
    end

    def assign_creator_from_context
      self.creator_id ||= self.class.creator_context_id
    end

    def normalize_role_and_contribution_type
      self.role = role.presence || AUTHOR_ROLE
      self.contribution_type = contribution_type.presence || CONTENT_CONTRIBUTION
    end

    # rubocop:todo Metrics/AbcSize
    # rubocop:todo Metrics/PerceivedComplexity
    # rubocop:todo Metrics/MethodLength
    # rubocop:todo-next Metrics/CyclomaticComplexity
    def notify_added_to_page # rubocop:todo Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength, Metrics/PerceivedComplexity
      return if skip_notifications
      return unless authorable.is_a?(BetterTogether::Page)
      return unless author_role?
      return unless author.is_a?(BetterTogether::Person)
      # Skip notifying if the assigned author created this authorship
      return if creator_id.present? && creator_id == author_id

      # Also skip if the current actor is the same person being added
      return if defined?(::Current) && ::Current.respond_to?(:person) && (::Current.person&.id == author_id)

      actor = defined?(::Current) && ::Current.respond_to?(:person) ? ::Current.person : nil
      BetterTogether::PageAuthorshipNotifier
        .with(record: authorable,
              page_id: authorable.id,
              action: 'added',
              actor_id: actor&.id,
              actor_name: actor&.name)
        .deliver_later(author)
    end
    # rubocop:enable Metrics/MethodLength
    # rubocop:enable Metrics/PerceivedComplexity

    # rubocop:enable Metrics/AbcSize
    # rubocop:todo-next Metrics/MethodLength
    def notify_removed_from_page # rubocop:todo Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
      return unless authorable.is_a?(BetterTogether::Page)
      return unless author_role?
      return unless author.is_a?(BetterTogether::Person)

      # Skip notifying when the acting person equals the removed author.
      # Prefer creator_context_id (thread-local) when provided, otherwise fall back to Current.person when available.
      return if self.class.creator_context_id.present? && self.class.creator_context_id == author_id
      # Skip notifying if the person removing is the same as the removed author
      return if defined?(::Current) && ::Current.respond_to?(:person) && (::Current.person&.id == author_id)

      actor = defined?(::Current) && ::Current.respond_to?(:person) ? ::Current.person : nil
      BetterTogether::PageAuthorshipNotifier
        .with(record: authorable,
              page_id: authorable.id,
              action: 'removed',
              actor_id: actor&.id,
              actor_name: actor&.name)
        .deliver_later(author)
    end
  end
end
