# frozen_string_literal: true

module BetterTogether
  module Billing
    # One tax a processor says it charged. `rate_ref` is the TaxRate id core gave it in a TaxComponent, or nil for a tax
    # the processor added that core knows nothing about.
    ChargedTax = Data.define(:rate_ref, :amount_cents)
  end
end
