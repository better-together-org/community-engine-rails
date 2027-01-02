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

      after_update_commit :cancel_pending_mfa_resets, if: :saved_change_to_encrypted_password?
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
      codes, digests = new_backup_codes
      with_lock do
        next if second_factor? || !validate_and_consume_otp!(code.to_s)

        self.otp_backup_codes = digests
        self.otp_required_for_login = true
        self.otp_enabled_at = Time.current
        # Cancels "remember me" cookies made before there was a second factor.
        self.remember_created_at = nil
        save!(validate: false)
        codes
      end
    end

    # :totp or :backup_code when the code is good, which also uses it up; otherwise nil.
    def verify_second_factor!(code)
      code = code.to_s.gsub(/[\s-]+/, '').downcase
      return if code.blank?

      used = consume_second_factor_code!(code)
      # Outside the lock: completing a reset locks the request first, then the account.
      cancel_pending_mfa_resets if used
      used
    end

    def replace_backup_codes!
      codes, digests = new_backup_codes
      with_lock do
        next unless second_factor?

        self.otp_backup_codes = digests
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

    def consume_second_factor_code!(code)
      with_lock do
        next unless second_factor?
        next :totp if validate_and_consume_otp!(code)

        :backup_code if backup_code_shaped?(code) && invalidate_otp_backup_code!(code)
      end
    end

    # Someone who can use their factor or change their password is not locked out.
    def cancel_pending_mfa_resets
      return unless person

      person.mfa_reset_requests.pending.each { |reset| reset.cancel!(by: person) }
    end

    # Ten slow hashes, made before the row is locked. The lock needs an unchanged record.
    def new_backup_codes
      codes = generate_otp_backup_codes!
      digests = otp_backup_codes
      restore_attributes(['otp_backup_codes'])
      [codes, digests]
    end

    # Spares the slow digest comparison for input that cannot be a code.
    def backup_code_shaped?(code)
      code.length == self.class.otp_backup_code_length * 2 && code.match?(/\A\h+\z/)
    end
  end
end
