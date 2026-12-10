# frozen_string_literal: true

require 'rails_helper'

# A term that ends on a calendar date, through the whole engine: the order, the start, the renewal and the lapse.
RSpec.describe 'Fixed-date subscription terms' do # rubocop:disable RSpec/DescribeClass
  include_context 'with subscription fixtures'

  let(:plan) do
    create(:better_together_billing_plan, processor: nil, processor_price_id: nil, processor_product_id: nil, billing_interval: 'month',
                                          amount_cents: 3000, currency: 'USD', accepted_payment_methods: %w[cash store_credit],
                                          grace_days: 7, renewal_lead_days: 14)
  end
  let(:season) do
    make_price(term_ends_on: Date.new(2027, 8, 31), term_starts_on: Date.new(2027, 6, 1), term_repeats: false, amount_cents: 9200)
  end
  let(:yearly) { make_price(term_ends_on: Date.new(2027, 8, 31), term_repeats: true, amount_cents: 36_500) }

  def make_price(**attrs)
    travel_to(Time.utc(2027, 1, 15)) do
      create(:better_together_billing_price, product: plan, platform: host_platform, currency: 'USD', term_end_kind: 'fixed_date', **attrs)
    end
  end

  def buy(price, at:)
    travel_to(at) do
      order = place_order(purpose: 'subscription', payment_method: 'cash', line_items: [{ purchasable: price }])
      pay_manually(order)
      follow_up
      order.reload
    end
  end

  def buy_rolled(rolled, at: Time.utc(2027, 7, 2, 15))
    travel_to(at) do
      order = place_order(purpose: 'subscription', payment_method: 'cash', line_items: [{ purchasable: rolling, rolled_over: rolled }])
      pay_manually(order)
      follow_up
      order.reload
    end
  end

  describe 'a one-time season' do
    let(:order) { buy(season, at: Time.utc(2027, 7, 2, 15)) }
    let(:term) { order.subject }

    it 'charges a share of the price by days left, and records the full price on the term' do
      expect(order.total_cents).to eq(6100)
      expect(term).to have_attributes(unit_amount_cents: 9200, price: season)
    end

    it 'runs to the end of its date with an end date set, so nothing renews' do
      expect(term.pay_subscription).to have_attributes(status: 'active', ends_at: Time.utc(2027, 9, 1), current_period_end: Time.utc(2027, 9, 1))
      expect(generate_renewal(term, at: Time.utc(2027, 8, 25))).to be_nil
      expect(term.reload.periods.count).to eq(1)
    end

    it 'ends on its date with no grace' do
      expect(advance(term, at: Time.utc(2027, 8, 31, 23, 59)).status).to eq('active')
      expect(advance(term, at: Time.utc(2027, 9, 1, 0, 1))).to have_attributes(status: 'canceled')
    end

    it 'is refused after its end date, and refuses an amount that is not what the term costs' do
      expect { buy(season, at: Time.utc(2027, 9, 2)) }.to raise_error(BetterTogether::Billing::Orders::Place::Refused)
      travel_to(Time.utc(2027, 7, 2, 15)) do
        expect { place_order(purpose: 'subscription', payment_method: 'cash', line_items: [{ purchasable: season, unit_amount_cents: 1 }]) }
          .to raise_error(BetterTogether::Billing::Orders::Place::Refused, /not what the term costs/)
      end
    end
  end

  describe 'a payment confirmed after the season ended' do
    before { [season, yearly] }

    let(:placed_in_time) do
      travel_to(Time.utc(2027, 8, 30, 12)) do
        place_order(purpose: 'subscription', payment_method: 'cash', line_items: [{ purchasable: season }])
      end
    end

    it 'grants no subscription and records what was paid for return' do
      order = placed_in_time

      travel_to(Time.utc(2027, 9, 2)) do
        pay_manually(order)
        follow_up
        BetterTogether::Billing::Subscriptions::Start.call(order: order.reload)
      end

      expect(order.reload.subject).to be_nil
      expect(BetterTogether::Billing::SubscriptionTerm.where(price: season)).to be_none
      refunds = order.payments.flat_map(&:refunds)
      expect(refunds.map(&:status)).to eq(['pending'])
      expect(refunds.first.amount_cents).to eq(order.total_cents)
    end

    it 'still confirms, before the end, an order placed in time' do
      order = placed_in_time

      travel_to(Time.utc(2027, 8, 31, 20)) do
        pay_manually(order)
        follow_up
      end

      expect(order.reload.subject).to be_a(BetterTogether::Billing::SubscriptionTerm)
    end

    it 'refuses to take the place of an expired order for an ended season' do
      travel_to(Time.utc(2027, 9, 2)) do
        expect { season.reserve! }.to raise_error(BetterTogether::Billing::FixedDateTerms::TermEnded)
      end
      expect { yearly.reserve! }.not_to raise_error
    end
  end

  describe 'a term that repeats every year' do
    let(:term) { buy(yearly, at: Time.utc(2027, 3, 3, 15)).subject }

    it 'runs to the date and has no end date, so it renews' do
      expect(term.pay_subscription).to have_attributes(ends_at: nil, current_period_end: Time.utc(2027, 9, 1))
      expect(term.unit_amount_cents).to eq(36_500)
    end

    it 'invoices the next term at the full price, held through the grace after the date' do
      period = generate_renewal(term, at: Time.utc(2027, 8, 20))

      expect(period).to have_attributes(sequence: 1, starts_at: Time.utc(2027, 9, 1), ends_at: Time.utc(2028, 9, 1))
      expect(period.order).to have_attributes(total_cents: 36_500, expires_at: Time.utc(2027, 9, 8))
    end

    it 'moves on to the following date when the invoice is paid in time' do
      generate_renewal(term, at: Time.utc(2027, 8, 20))
      pay_renewal(term, at: Time.utc(2027, 8, 25))

      expect(term.reload.pay_subscription).to have_attributes(status: 'active', current_period_end: Time.utc(2028, 9, 1))
    end

    it 'keeps access through the grace, then lapses and cancels the invoice rather than restarting the term' do
      generate_renewal(term, at: Time.utc(2027, 8, 20))
      expect(advance(term, at: Time.utc(2027, 9, 1, 1)).status).to eq('past_due')
      expect(advance(term, at: Time.utc(2027, 9, 8, 0, 1)).status).to eq('unpaid')

      expect(term.reload.periods.last.order.reload.status).to eq('cancelled')
    end
  end

  describe 'a plan change' do
    let(:term) { buy(yearly, at: Time.utc(2027, 3, 3, 15)).subject }
    let(:check) { BetterTogether::Billing::Subscriptions::PlanChangeCheck.new(term) }

    it 'is not offered now on a fixed-date term' do
      other = make_price(term_ends_on: Date.new(2027, 8, 31), term_repeats: true, amount_cents: 40_000)

      expect(check.refusal(other, now: true)).to eq(:fixed_date_term)
      expect(check.refusal(other)).to be_nil
    end

    it 'is refused to a price that ends on another date or after a length' do
      other_date = make_price(term_ends_on: Date.new(2027, 9, 30), term_repeats: true, amount_cents: 40_000)
      by_length = create(:better_together_billing_price, product: plan, platform: host_platform, currency: 'USD', kind: 'recurring',
                                                         interval: 'year', interval_count: 1, amount_cents: 20_000)

      expect([other_date, by_length].map { |price| check.refusal(price) }).to eq(%i[different_term_end different_term_end])
    end
  end

  it 'leaves a length-based plan exactly as it was' do
    term = start_subscription

    expect(term.pay_subscription).to have_attributes(ends_at: nil, current_period_end: Time.utc(2027, 2, 28, 15))
    expect(term.periods.sole.order.total_cents).to eq(3000)
  end

  describe 'a late purchase rolled into the next full term' do
    let!(:rolling) do
      make_price(term_ends_on: Date.new(2027, 8, 31), term_repeats: true, amount_cents: 36_500, short_first_term: 'rollover_full',
                 min_days_left: 92)
    end

    it 'charges the full price once and runs one subscription to the end of the next term' do
      order = buy_rolled(true)
      term = order.subject

      expect(order.total_cents).to eq(36_500)
      expect(order.line_items.first).to be_rolled_over
      expect(term).to be_rolled_over
      expect(term.pay_subscription.current_period_end).to eq(Time.utc(2028, 9, 1))
      expect(term.period_end(1)).to eq(Time.utc(2029, 9, 1))
    end

    it 'gives the short prorated term to a buyer who declines' do
      order = buy_rolled(false)

      expect(order.total_cents).to eq(6100)
      expect(order.subject).not_to be_rolled_over
      expect(order.subject.pay_subscription.current_period_end).to eq(Time.utc(2027, 9, 1))
    end

    it 'does not roll an early buyer, and refuses an amount that ignores the choice' do
      expect(buy_rolled(true, at: Time.utc(2027, 3, 3)).subject).not_to be_rolled_over
      travel_to(Time.utc(2027, 7, 2, 15)) do
        expect { place_order(purpose: 'subscription', payment_method: 'cash', line_items: [{ purchasable: rolling, unit_amount_cents: 6100 }]) }
          .to raise_error(BetterTogether::Billing::Orders::Place::Refused, /not what the term costs/)
      end
    end
  end
end
