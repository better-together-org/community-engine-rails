# frozen_string_literal: true

module BetterTogether
  module Billing
    module Orders
      # What a processor actually charged, when it is not what core worked out: the order takes the charged total and
      # tax (so it is paid, and the tax report counts what was collected), keeps what core worked out, and is marked for
      # review. Only when the one payment is the whole order: a part payment is just flagged. True when marked.
      class RecordCharged
        def self.call(...) = new(...).call

        def initialize(order:, payment:, asked_cents:, taxes: nil)
          @order = order
          @payment = payment
          @asked_cents = asked_cents
          @taxes = taxes
        end

        def call
          order.with_lock do
            next false unless order.review_reason.nil? && whole_order? && differs?

            keep_calculated
            apply_taxes if taxes
            order.save!
            true
          end
        end

        private

        attr_reader :order, :payment, :asked_cents, :taxes

        def whole_order? = asked_cents == order.total_cents

        def differs? = payment.amount_cents != order.total_cents || (taxes && charged_by_rate != calculated_by_rate)

        def charged_by_rate = sums(taxes.map { |tax| [tax.rate_ref, tax.amount_cents] })

        def calculated_by_rate = sums(order.tax_lines.map { |line| [line.tax_rate_id, line.amount_cents] })

        def sums(pairs) = pairs.group_by(&:first).transform_values { |rows| rows.sum(&:last) }.reject { |_, cents| cents.zero? }

        def keep_calculated
          order.assign_attributes(review_reason: 'charge_mismatch', calculated_total_cents: order.total_cents,
                                  calculated_tax_cents: order.tax_cents, total_cents: payment.amount_cents)
        end

        # Each rate's charged amount goes on its first tax line; a tax core had not worked out gets a line of its own.
        def apply_taxes
          remaining = charged_by_rate
          order.tax_lines.each { |line| line.update!(amount_cents: remaining.delete(line.tax_rate_id).to_i) }
          remaining.each { |rate_ref, cents| add_tax_line(rate_ref, cents) }
          restate_totals
        end

        def add_tax_line(rate_ref, cents)
          rate = rate_ref && TaxRate.find_by(id: rate_ref, platform_id: order.platform_id)
          order.line_items.first.tax_lines.create!(
            platform_id: order.platform_id, order:, tax_rate: rate, amount_cents: cents,
            included: order.prices_include_tax == true, **described(rate)
          )
        end

        # A tax with no rate of ours (made at the processor) is still recorded, under a plain name.
        def described(rate) = { label: rate&.label || 'Tax', rate: rate&.rate || 0, authority: rate&.authority || 'other' }

        def restate_totals
          lines = order.tax_lines.reload
          order.line_items.each { |item| item.update!(tax_totals(lines.select { |line| line.line_item_id == item.id })) }
          order.assign_attributes(tax_totals(lines))
        end

        def tax_totals(lines) = { tax_cents: lines.sum(&:amount_cents), included_tax_cents: lines.select(&:included).sum(&:amount_cents) }
      end
    end
  end
end
