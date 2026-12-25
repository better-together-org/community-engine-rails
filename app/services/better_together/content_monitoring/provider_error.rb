# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # A provider that could not be reached or did not accept a submission. Worth trying again.
    class ProviderError < StandardError; end
  end
end
