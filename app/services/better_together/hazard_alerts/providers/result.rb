# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    module Providers
      # complete is false when the feed was truncated or partly unreadable: nothing is then closed.
      Result = Data.define(:alerts, :complete)
    end
  end
end
