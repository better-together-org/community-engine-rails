# frozen_string_literal: true

module BetterTogether
  # A platform's key for signing OpenID Connect ID tokens. The private half is
  # encrypted, never rendered or exported, and erased once the key is retired.
  class OidcSigningKey < BetterTogether::PlatformRecord
    ALGORITHM = 'RS256'
    KEY_BITS = 2048
    ROTATE_AFTER = 90.days
    # How long a superseded key stays published so tokens it signed still verify.
    RETIRE_AFTER = 7.days

    encrypts :private_key
    self.filter_attributes += [:private_key]

    enum :status, { active: 'active', retiring: 'retiring', retired: 'retired' }

    before_validation :generate_key_material, on: :create

    validates :kid, presence: true, uniqueness: true
    validates :algorithm, inclusion: { in: [ALGORITHM] }
    validates :private_key, presence: true, unless: :retired?

    scope :published, -> { where(status: %w[active retiring]).order(activated_at: :desc) }

    class << self
      # The key that signs for this platform, created on first use.
      def current_for!(platform)
        active.find_by(platform:) || create!(platform:)
      rescue ActiveRecord::RecordNotUnique
        active.find_by!(platform:)
      end

      # Supersedes the active key and returns its replacement. With revoke, for a key that may
      # have leaked, every earlier key is withdrawn at once instead of staying published.
      def rotate!(platform, revoke: false)
        transaction do
          # Lock the row without reloading: a loaded platform is often dirty from settings defaults.
          BetterTogether::Platform.where(id: platform.id).lock.pick(:id)
          active.where(platform:).find_each(&:supersede!)
          retiring.where(platform:).find_each(&:retire!) if revoke
          create!(platform:)
        end
      end

      # Withdraws every published key without issuing another, for a provider that is switched off.
      def revoke_all!(platform)
        transaction { published.where(platform:).find_each(&:retire!) }
      end

      def due_for_rotation
        active.where(activated_at: ..ROTATE_AFTER.ago)
      end

      def due_for_retirement
        retiring.where(superseded_at: ..RETIRE_AFTER.ago)
      end
    end

    # supersede! and retire! never read the private key, so a key that can no longer be
    # decrypted can still be replaced.
    def supersede!
      update_columns(status: 'retiring', superseded_at: Time.current, updated_at: Time.current)
    end

    def retire!
      update_columns(status: 'retired', private_key: nil, updated_at: Time.current)
    end

    # Public key in JWK form, for the published key set.
    def public_jwk
      public_key.symbolize_keys
    end

    def jwk
      JWT::JWK.new(OpenSSL::PKey::RSA.new(private_key), { kid_generator: JWT::JWK::Thumbprint })
    end

    def serializable_hash(options = nil)
      super.except('private_key')
    end

    private

    def generate_key_material
      self.private_key ||= OpenSSL::PKey::RSA.new(KEY_BITS).to_pem
      self.kid = jwk.kid
      self.public_key = jwk.export.merge(use: 'sig', alg: ALGORITHM)
      self.activated_at ||= Time.current
    end
  end
end
