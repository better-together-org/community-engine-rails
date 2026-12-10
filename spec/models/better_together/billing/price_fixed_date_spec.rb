# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Billing::Price, 'fixed-date terms' do # rubocop:disable RSpec/SpecFilePathFormat, RSpec/DescribeMethod
  include_context 'with billing switched on'

  let!(:platform) { configure_host_platform }
  let(:plan) { create(:better_together_billing_plan, platform:, processor: nil, processor_price_id: nil, processor_product_id: nil) }
  let(:ends_on) { Time.current.to_date + 60 }

  def build_price(**attrs)
    build(:better_together_billing_price, product: plan, platform:, kind: 'recurring', interval: 'year', interval_count: 1,
                                          term_end_kind: 'fixed_date', term_ends_on: ends_on, term_repeats: true, **attrs)
  end

  it 'is a length-based price by default, as before' do
    expect(create(:better_together_billing_price, product: plan, platform:)).to have_attributes(term_end_kind: 'length', fixed_date?: false)
  end

  it 'takes a yearly recurring schedule when it ends on a date' do
    expect(create(:better_together_billing_price, product: plan, platform:, term_end_kind: 'fixed_date', term_ends_on: ends_on,
                                                  term_repeats: true))
      .to have_attributes(kind: 'recurring', interval: 'year', interval_count: 1, repeating_fixed_date?: true)
  end

  it 'refuses a past end date, a start after the end, and a start on a repeating price' do
    expect(build_price(term_ends_on: Date.current - 1)).not_to be_valid
    expect(build_price(term_repeats: false, short_first_term: 'full', term_starts_on: ends_on + 1)).not_to be_valid
    expect(build_price(term_starts_on: ends_on - 10)).not_to be_valid
  end

  it 'needs a start date to share a one-time season by days, unless the full price is charged' do
    expect(build_price(term_repeats: false)).not_to be_valid
    expect(build_price(term_repeats: false, short_first_term: 'full')).to be_valid
    expect(build_price(term_repeats: false, term_starts_on: ends_on - 30)).to be_valid
  end

  it 'allows next_term only when it repeats, and a repeating end only within a year' do
    expect(build_price(term_repeats: false, short_first_term: 'next_term', term_starts_on: ends_on - 30)).not_to be_valid
    expect(build_price(term_ends_on: Date.current + 400)).not_to be_valid
  end

  it 'allows a roll-over only on a price that repeats' do
    expect(build_price(term_repeats: true, short_first_term: 'rollover_full')).to be_valid
    expect(build_price(term_repeats: true, short_first_term: 'rollover_prorated')).to be_valid
    expect(build_price(term_repeats: false, short_first_term: 'rollover_full', term_starts_on: ends_on - 30)).not_to be_valid
  end

  it 'is only for a plan paid by methods settled here' do
    online = create(:better_together_billing_plan, platform:, processor: 'stripe')

    expect(build_price(product: online)).not_to be_valid
    expect(build_price(product: create(:better_together_billing_product, platform:))).not_to be_valid
  end

  it 'refuses date fields on a length-based price' do
    expect(build(:better_together_billing_price, product: plan, platform:, term_ends_on: ends_on)).not_to be_valid
  end

  it 'never changes once made, like the rest of the price' do
    price = build_price.tap(&:save!)

    expect(price.update(term_ends_on: ends_on + 1)).to be(false)
    expect(price.errors[:base]).to be_present
  end

  it 'is not for sale once a one-time season has ended' do
    price = build_price(term_repeats: false, short_first_term: 'full').tap(&:save!)

    expect(price).to be_purchasable
    travel_to(ends_on.in_time_zone + 2.days) { expect(price).not_to be_purchasable }
  end

  it 'allows a move only between repeating prices on the same month and day' do
    one = build_price(term_ends_on: Date.new(2030, 8, 31), term_repeats: true)
    same = build_price(term_ends_on: Date.new(2031, 8, 31), term_repeats: true)
    other = build_price(term_ends_on: Date.new(2030, 9, 30), term_repeats: true)

    expect(one.same_term_end_as?(same)).to be(true)
    expect(one.same_term_end_as?(other)).to be(false)
    expect(one.same_term_end_as?(build(:better_together_billing_price))).to be(false)
  end
end
