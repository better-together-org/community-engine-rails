# frozen_string_literal: true

module BetterTogether
  module Billing
    # One tax a processor is to bill on a line or a subscription. `ref` is the TaxRate id, `rate` a fraction, and
    # `inclusive` says whether the price already holds it.
    TaxComponent = Data.define(:ref, :label, :rate, :inclusive, :country_iso, :region_code, :registration_number) do
      def self.for(tax_rate, inclusive:, label: tax_rate.label, rate: tax_rate.rate, registration_number: nil)
        zone = tax_rate.tax_zone
        new(ref: tax_rate.id, label:, rate:, inclusive:, country_iso: zone.country.iso_code,
            region_code: region_of(zone), registration_number:)
      end

      def self.region_of(zone) = zone.state && zone.state.iso_code.split('-', 2).last
    end
  end
end
