# frozen_string_literal: true

module BetterTogether
  # A code-app second factor with one-time backup codes. Uses devise-two-factor's storage and code
  # checks, not its sign-in strategy, so that one later step can ask for it on every way in.
  module SecondFactorAccount
    extend ActiveSupport::Concern

    SECRET_ATTRIBUTES = %w[otp_secret consumed_timestep otp_backup_codes otp_required_for_login otp_enabled_at].freeze

    included do
      include ::Devise::Models::TwoFactorAuthenticatable
      include ::Devise::Models::TwoFactorBackupable
    end

    def self.available?
      config = ActiveRecord::Encryption.config
      config.has_primary_key?.present? && config.has_key_derivation_salt?.present?
    end

    def second_factor?
      otp_required_for_login?
    end

    # A new secret to add to a code app. Nothing is asked for at sign-in until a code from it is confirmed.
    def start_second_factor_enrolment!
      return false unless SecondFactorAccount.available?

      with_lock do
        # Checked after the lock reloads the row, so an older copy cannot replace a confirmed secret.
        next false if second_factor?

        self.otp_secret = self.class.generate_otp_secret
        self.consumed_timestep = nil
        save!(validate: false)
        otp_secret
      end
    end

    # Returns the backup codes, shown once, or nil when the code is wrong.
    def confirm_second_factor!(code)
      with_lock do
        next if second_factor? || !validate_and_consume_otp!(code.to_s)

        codes = generate_otp_backup_codes!
        self.otp_required_for_login = true
        self.otp_enabled_at = Time.current
        save!(validate: false)
        codes
      end
    end

    # :totp or :backup_code when the code is good, which also uses it up; otherwise nil.
    def verify_second_factor!(code)
      code = code.to_s.gsub(/[\s-]+/, '').downcase
      return if code.blank?

      with_lock do
        next unless second_factor?
        next :totp if validate_and_consume_otp!(code)

        :backup_code if backup_code_shaped?(code) && invalidate_otp_backup_code!(code)
      end
    end

    def replace_backup_codes!
      with_lock do
        next unless second_factor?

        codes = generate_otp_backup_codes!
        save!(validate: false)
        codes
      end
    end

    def remove_second_factor!
      with_lock do
        assign_attributes(otp_secret: nil, consumed_timestep: nil, otp_backup_codes: nil,
                          otp_required_for_login: false, otp_enabled_at: nil)
        save!(validate: false)
      end
    end

    # Devise's list of attributes never to serialize does not know these.
    def serializable_hash(options = nil)
      options = options.to_h.dup
      options[:except] = Array(options[:except]).map(&:to_s) | SECRET_ATTRIBUTES
      super
    end

    private

    # Spares the slow digest comparison for input that cannot be a code.
    def backup_code_shaped?(code)
      code.length == self.class.otp_backup_code_length * 2 && code.match?(/\A\h+\z/)
    end
  end
end
