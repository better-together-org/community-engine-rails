# frozen_string_literal: true

module BetterTogether
  module Billing
    module Subscriptions
      # The tax a subscription's next invoice should carry: today's registrations and the rates in force on the next
      # billing date, for the place the subscriber was last taxed for.
      class TaxNow
        def self.call(term:) = new(term:).call

        def self.result(term:, seller: nil, at: nil) = new(term:, seller:, at:).result

        def initialize(term:, seller: nil, at: nil)
          @term = term
          @seller = seller
          @at = at
        end

        def call
          result.lines.map do |line|
            TaxComponent.for(line.tax_rate, inclusive: line.included, label: line.label, rate: line.rate,
                                            registration_number: line.registration_number)
          end
        end

        def result
          place = GenerateRenewal.new(term:).tax_address
          Tax::Calculator.call(platform: term.platform, seller: seller || starting_order&.seller, items: [item],
                               country_iso: place[:country_iso], region_code: place[:region_code],
                               settlement: place[:settlement], at: at || next_billing_date)
        end

        private

        attr_reader :term, :seller, :at

        def item = Tax::Calculator::Item.new(amount_cents: term.unit_amount_cents, tax_category: term.price.purchasable_tax_category)

        def next_billing_date
          [term.pay_subscription.current_period_end, Time.current].compact.max
        end

        def starting_order = term.platform.billing_orders.where(subject: term).order(:created_at).first
      end
    end
  end
end
