# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    module Providers
      # complete is false when the feed was truncated: nothing is then stored or closed.
      # unreadable counts entries the provider had to skip: the rest are stored, nothing is closed.
      Result = Data.define(:alerts, :complete, :unreadable) do
        def initialize(alerts:, complete:, unreadable: 0)
          super
        end
      end
    end
  end
end
