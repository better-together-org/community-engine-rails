# frozen_string_literal: true

module BetterTogether
  # One submission of a record's text to a scanning provider. Its id is the only reference the provider gets.
  class MonitoringScan < PlatformRecord
    enum :status, { pending: 'pending', clean: 'clean', flagged: 'flagged', unscanned: 'unscanned',
                    superseded: 'superseded' }, prefix: true

    belongs_to :scannable, polymorphic: true, optional: true

    validates :provider, :digest, :status, presence: true

    def awaiting_verdict?
      status_pending? || status_unscanned?
    end
  end
end
