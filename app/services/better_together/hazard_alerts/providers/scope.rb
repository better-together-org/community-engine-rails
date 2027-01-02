# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    module Providers
      # What the covered places need, so a provider can narrow its request.
      Scope = Data.define(:points, :area_codes)
    end
  end
end
