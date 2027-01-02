# frozen_string_literal: true

module BetterTogether
  # A manager's request to turn off the second factor of someone locked out of their account. Nothing happens for
  # HOLD, during which the person, who is emailed, can cancel. The records are the audit trail.
  class MfaResetRequest < BetterTogether::PlatformRecord
    HOLD = 72.hours
    CANCEL_PURPOSE = :cancel_mfa_reset

    belongs_to :subject, class_name: 'BetterTogether::Person', inverse_of: :mfa_reset_requests
    # Kept, without a name, if the manager's account is later deleted.
    belongs_to :requested_by, class_name: 'BetterTogether::Person', optional: true, inverse_of: :requested_mfa_resets
    belongs_to :cancelled_by, class_name: 'BetterTogether::Person', optional: true,
                              inverse_of: :cancelled_mfa_resets

    enum :status, { pending: 'pending', cancelled: 'cancelled', completed: 'completed' },
         default: :pending, validate: true

    validates :identity_check, presence: true, length: { maximum: 1000 }
    validates :requested_by, presence: true, on: :create
    validate :not_own_account, :subject_is_eligible, :single_pending_request, on: :create

    before_validation :set_execute_after, on: :create
    after_create_commit :announce

    scope :latest_first, -> { order(created_at: :desc) }

    def self.find_by_cancel_token(token)
      find_signed(token.to_s, purpose: CANCEL_PURPOSE)
    end

    def cancel_token
      # No expiry: the link works for as long as the request is pending, however late the job runs.
      signed_id(purpose: CANCEL_PURPOSE)
    end

    def cancel!(by:)
      cancelled = with_lock do
        next false unless pending?

        update!(status: :cancelled, cancelled_by: by, resolved_at: Time.current)
      end
      mail_subject(:cancelled) if cancelled
      cancelled
    end

    # Turns the factor off, once the hold has passed and nothing has changed since the request.
    def complete!
      outcome = with_lock do
        next unless pending? && execute_after <= Time.current
        next :moot unless still_wanted?

        remove_factor
        update!(status: :completed, resolved_at: Time.current)
        :completed
      end
      return cancel!(by: nil) if outcome == :moot

      mail_subject(:completed) if outcome == :completed
    end

    private

    def set_execute_after
      self.execute_after = HOLD.from_now
    end

    def not_own_account
      errors.add(:base, :own_account) if subject && subject == requested_by
    end

    # One answer for every reason, so the form does not say who has an account or a factor.
    def subject_is_eligible
      return if subject.blank? || platform.blank?
      return errors.add(:base, :not_eligible) unless member_with_factor?

      errors.add(:base, :manages_a_platform) if manages_a_platform? && !requester_manages_host?
    end

    def member_with_factor?
      subject.user&.second_factor? && platform.person_platform_memberships.current.exists?(member: subject)
    end

    # Accounts are shared between platforms, so a manager of one must not be able to reset another's manager.
    def manages_a_platform?
      BetterTogether::PersonPlatformMembership.current.where(member: subject).includes(:joinable)
                                              .any? { |membership| subject.platform_manager?(membership.joinable) }
    end

    def requester_manages_host?
      requested_by&.platform_manager?(BetterTogether::Platform.find_by(host: true))
    end

    def single_pending_request
      # Only once the person is known to be eligible here, so nothing is said about anyone else.
      return unless subject_id && errors.empty?

      pending = self.class.pending.where(subject_id:)
      return unless pending.exists?

      # A reset waiting on another platform gets the same answer as any other refusal.
      errors.add(:base, pending.for_platform(platform).exists? ? :taken : :not_eligible)
    end

    # The rules are checked again, since either person's standing may have changed during the hold.
    def still_wanted?
      return false unless member_with_factor? && requested_by&.platform_manager?(platform)
      return false if manages_a_platform? && !requester_manages_host?

      # A factor turned on after the request shows the person is not locked out.
      subject.user.otp_enabled_at <= created_at
    end

    def remove_factor
      subject.user.remove_second_factor!
      subject.user.forget_me!
    end

    def announce
      mail_subject(:requested)
      BetterTogether::MfaResetJob.set(wait_until: execute_after).perform_later(id)
    end

    def mail_subject(event)
      BetterTogether::MfaResetMailer.with(request: self).public_send(event).deliver_later
    end
  end
end
