# frozen_string_literal: true

module BetterTogether
  # A request for help. It belongs to the platform it came from and is answered by the staff of
  # the recipient platform, which is computed (Support::RecipientResolver), never chosen in a form.
  class SupportRequest < PlatformRecord
    CATEGORIES = %w[sign_in_account membership content technical billing privacy other].index_by(&:itself).freeze
    STATUSES = %w[unconfirmed open in_progress waiting_on_requester resolved closed].index_by(&:itself).freeze
    SOURCES = %w[web public email].index_by(&:itself).freeze

    # Set while planting a seed packet: history may name a person the packet does not carry.
    attr_accessor :planted

    encrypts :subject
    encrypts :guest_name
    encrypts :guest_email, deterministic: true, downcase: true

    belongs_to :recipient_platform, class_name: 'BetterTogether::Platform'
    belongs_to :requester, class_name: 'BetterTogether::Person', optional: true
    belongs_to :assignee, class_name: 'BetterTogether::Person', optional: true
    belongs_to :parent, class_name: 'BetterTogether::SupportRequest', optional: true
    has_many :escalations, class_name: 'BetterTogether::SupportRequest', foreign_key: :parent_id,
                           inverse_of: :parent, dependent: :nullify
    has_many :messages, class_name: 'BetterTogether::SupportMessage', inverse_of: :support_request,
                        dependent: :destroy
    has_many :events, class_name: 'BetterTogether::SupportEvent', inverse_of: :support_request,
                      dependent: :delete_all

    enum :category, CATEGORIES, prefix: true, validate: true
    enum :status, STATUSES, prefix: true, validate: true, default: 'open'
    enum :source, SOURCES, prefix: true, validate: true, default: 'web'

    validates :subject, presence: true, length: { maximum: 200 }
    # Only on create: account deletion later removes the requester and keeps the thread.
    validates :requester, presence: true, on: :create, if: -> { !planted && guest_email.blank? && !source_public? }
    validates :guest_name, :guest_email, presence: true, on: :create, if: :source_public?
    validates :guest_name, length: { maximum: 100 }
    validates :guest_email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true

    before_validation :assign_recipient_platform, on: :create

    # The private link for a person without an account. It stops working if the address changes;
    # only a digest of the address travels inside it.
    generates_token_for :guest_access, expires_in: 30.days do
      Digest::SHA256.hexdigest(guest_email.to_s)
    end

    def from_guest?
      requester_id.nil? && guest_email.present?
    end

    scope :confirmed, -> { where.not(status: 'unconfirmed') }

    # Asked of another platform's staff (by a hosted platform of its operator).
    def sent_to_operator?
      recipient_platform_id != platform_id
    end

    private

    def assign_recipient_platform
      return unless platform

      # A planted request was answered by its own platform (the only kind a packet carries).
      self.recipient_platform = planted ? platform : BetterTogether::Support::RecipientResolver.recipient_for(platform, requester)
    end
  end
end
