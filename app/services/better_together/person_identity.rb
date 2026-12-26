# frozen_string_literal: true

module BetterTogether
  # The one answer to "what may this viewer see of this person": name, picture and pseudonym.
  # Members see names. Others see a pseudonym unless the person is public or chose to be named.
  class PersonIdentity
    # :content for anything posted or listed, :credit for authorship, :conversation for shared threads.
    CONTEXTS = %i[content credit conversation].freeze
    CACHE_STAMP_KEY = 'better_together/person_identity/stamp'

    # Nothing is hidden until a platform starts offering public profiles.
    def self.protection_on?(platform = ::Current.platform)
      BetterTogether::FeatureGate.rollout_for(BetterTogether::ProfileVisibility::PUBLIC_FEATURE_KEY, platform:) != 'off'
    end

    # Changes whenever anyone's name or visibility does, so cached fragments never outlive a choice.
    def self.cache_stamp
      Rails.cache.fetch(CACHE_STAMP_KEY) { SecureRandom.hex(8) }
    end

    def self.expire_cache_stamp
      Rails.cache.delete(CACHE_STAMP_KEY)
    end

    # Loads the accounts behind a list's people in one go, since naming each one asks whether it is
    # claimed. +person+ is the association on each record that holds the person. Returns the records.
    def self.preload(records, person: nil)
      return records unless protection_on?

      loaded = records.to_a
      ActiveRecord::Associations::Preloader.new(records: loaded.compact,
                                                associations: person ? { person => :user } : :user).call
      records
    end

    # For callers without view helpers: works out whether the viewer is a member here.
    def self.for(person, viewer: nil, context: :content)
      new(person, viewer:, member: member?(viewer), context:)
    end

    # Callers naming many people ask this once and pass the answer to +new+.
    def self.member?(viewer)
      return false unless viewer.present? && protection_on?

      # Jobs and file builders can run with no current platform; the host's members are meant then.
      BetterTogether::PlatformMembers.new(::Current.platform || BetterTogether::Platform.find_by(host: true)).include?(viewer)
    end

    def initialize(person, viewer: nil, member: false, context: :content)
      @person = person
      @own = viewer.present? && viewer.id == person.id
      @member = member
      @context = context.to_sym
    end

    attr_reader :person

    def name_visible?
      return true unless protected?

      own || member || context == :conversation || named_to_outsiders?
    end

    def photo_visible?
      return true unless protected?
      return true if own || context == :conversation || person.privacy_public?
      return person.privacy_community? || credit_photo? if member

      credit_photo?
    end

    def name
      name_visible? ? person.name : pseudonym
    end

    # Stable for a person on a platform, and not reversible to their id.
    def pseudonym
      words = I18n.t('better_together.person_identity.words').split(',')

      I18n.t('better_together.person_identity.pseudonym',
             word: words[digest[0, 8].to_i(16) % words.size], code: digest[8, 4].upcase)
    end

    # For element ids: a record id would tie a pseudonym to the person behind it.
    def pseudonym_dom_id
      "mention_pseudonym_#{digest[0, 12]}" unless name_visible?
    end

    # A plain generated figure, coloured from the digest, never derived from the photo.
    def avatar_data_uri
      hue = digest[12, 4].to_i(16) % 360
      svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">' \
            "<rect width=\"64\" height=\"64\" fill=\"hsl(#{hue},45%,38%)\"/>" \
            '<circle cx="32" cy="24" r="12" fill="#fff"/><path d="M10 60c2-15 11-20 22-20s20 5 22 20z" fill="#fff"/></svg>'

      "data:image/svg+xml;base64,#{Base64.strict_encode64(svg)}"
    end

    private

    attr_reader :own, :member, :context

    # Unclaimed profiles and copies from other platforms are governed elsewhere.
    def protected?
      return @protected if defined?(@protected)

      @protected = self.class.protection_on? && !person.governed_elsewhere? && person.claimed?
    end

    # A credit opt-out beats the choice to be named; a public profile is named whatever else.
    def named_to_outsiders?
      return person.privacy_public? if context == :credit && person.anonymous_credits?

      open_name? || context == :credit
    end

    def open_name?
      person.privacy_public? || person.identity_disclosure_named?
    end

    def credit_photo?
      context == :credit && !person.anonymous_credits? && person.identity_disclosure_named?
    end

    def digest
      @digest ||= OpenSSL::HMAC.hexdigest(
        'SHA256', Rails.application.key_generator.generate_key('better_together/person_pseudonym'),
        "#{::Current.platform&.id}:#{person.id}"
      )
    end
  end
end
