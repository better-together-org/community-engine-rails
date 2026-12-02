# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Billing::TermEnd do
  def price(ends_on:, amount: 36_500, **rules)
    build_stubbed(:better_together_billing_price, kind: 'recurring', interval: 'year', interval_count: 1, amount_cents: amount,
                                                  term_end_kind: 'fixed_date', term_ends_on: ends_on, **rules)
  end

  def term(price, zone: 'UTC') = described_class.new(price, time_zone: zone)

  def rollover(mode, **rules) = price(ends_on: Date.new(2027, 8, 31), term_repeats: true, short_first_term: mode, min_days_left: 92, **rules)

  describe 'where a term ends' do
    it 'ends at the start of the day after the date, in the platform zone, stored in UTC' do
      ends = term(price(ends_on: Date.new(2027, 8, 31)), zone: 'America/St_Johns').end_at(anchor: Time.utc(2027, 5, 1))

      expect(ends).to eq(Time.utc(2027, 9, 1, 2, 30)) # Newfoundland daylight time is UTC-2:30
    end

    it 'does not move with a daylight saving change between purchase and end' do
      ends = term(price(ends_on: Date.new(2027, 11, 30)), zone: 'America/St_Johns').end_at(anchor: Time.utc(2027, 3, 1))

      expect(ends).to eq(Time.utc(2027, 12, 1, 3, 30)) # standard time, UTC-3:30
    end

    it 'runs once for a season' do
      season = term(price(ends_on: Date.new(2027, 8, 31), term_starts_on: Date.new(2027, 6, 1)))

      expect(season.end_at(anchor: Time.utc(2027, 6, 10))).to eq(Time.utc(2027, 9, 1))
      expect { season.end_at(anchor: Time.utc(2027, 6, 10), index: 1) }.to raise_error(ArgumentError)
    end

    it 'repeats on the same month and day every year, counted from the purchase' do
      yearly = term(price(ends_on: Date.new(2027, 8, 31), term_repeats: true))
      anchor = Time.utc(2027, 3, 3, 12)

      expect((0..2).map { |index| yearly.end_at(anchor:, index:) }).to eq([Time.utc(2027, 9, 1), Time.utc(2028, 9, 1), Time.utc(2029, 9, 1)])
    end

    it 'ends on the next date when bought after this year\'s date' do
      yearly = term(price(ends_on: Date.new(2027, 8, 31), term_repeats: true))

      expect(yearly.end_at(anchor: Time.utc(2027, 9, 5))).to eq(Time.utc(2028, 9, 1))
    end

    it 'ends a February 29 date on February 28 in years without one' do
      leap = term(price(ends_on: Date.new(2028, 2, 29), term_repeats: true))
      anchor = Time.utc(2027, 12, 1)

      expect([0, 1, 2].map { |index| leap.end_at(anchor:, index:) }).to eq([Time.utc(2028, 3, 1), Time.utc(2029, 3, 1), Time.utc(2030, 3, 1)])
    end

    it 'starts a buyer with too few days left on the term after the next, when the steward chose next_term' do
      yearly = term(price(ends_on: Date.new(2027, 8, 31), term_repeats: true, short_first_term: 'next_term', min_days_left: 30))

      expect(yearly.end_at(anchor: Time.utc(2027, 8, 20))).to eq(Time.utc(2028, 9, 1))
      expect(yearly.end_at(anchor: Time.utc(2027, 7, 20))).to eq(Time.utc(2027, 9, 1))
    end
  end

  describe 'sale' do
    let(:season) { term(price(ends_on: Date.new(2027, 8, 31), term_starts_on: Date.new(2027, 6, 1), min_days_left: 5)) }

    it 'is open until the season ends, with enough days left' do
      expect(season.sale_closed?(now: Time.utc(2027, 8, 26, 12))).to be(false)
    end

    it 'closes with fewer than the minimum days left' do
      expect(season.sale_closed?(now: Time.utc(2027, 8, 28, 12))).to be(true)
    end

    it 'is closed after the end date' do
      expect(season.sale_closed?(now: Time.utc(2027, 9, 1, 0, 1))).to be(true)
    end

    it 'is never closed for a repeating price' do
      expect(term(price(ends_on: Date.new(2027, 8, 31), term_repeats: true)).sale_closed?(now: Time.utc(2027, 8, 31, 20))).to be(false)
    end
  end

  describe 'the first term\'s amount' do
    let(:season) { price(ends_on: Date.new(2027, 8, 31), term_starts_on: Date.new(2027, 6, 1), amount: 9_200) } # 92 days

    it 'is the full price before the season starts, and on its first day' do
      expect(term(season).first_term_amount_cents(now: Time.utc(2027, 5, 1))).to eq(9_200)
      expect(term(season).first_term_amount_cents(now: Time.utc(2027, 6, 1, 8))).to eq(9_200)
    end

    it 'is a share by calendar days left, counting today and the end date, rounded half up to the cent' do
      expect(term(season).first_term_amount_cents(now: Time.utc(2027, 7, 2, 8))).to eq(6_100) # 61 of 92 days
      odd = price(ends_on: Date.new(2027, 8, 31), term_starts_on: Date.new(2027, 6, 1), amount: 1_001)
      expect(term(odd).first_term_amount_cents(now: Time.utc(2027, 7, 2, 8))).to eq(664) # 663.66
    end

    it 'is never below one day\'s share or above the price' do
      expect(term(season).first_term_amount_cents(now: Time.utc(2027, 8, 31, 8))).to eq(100)
    end

    it 'is the full price when the steward chose that' do
      full = price(ends_on: Date.new(2027, 8, 31), term_starts_on: Date.new(2027, 6, 1), short_first_term: 'full')

      expect(term(full).first_term_amount_cents(now: Time.utc(2027, 7, 15))).to eq(36_500)
    end

    it 'shares a repeating term from the day after the last end, by the days in that term' do
      yearly = price(ends_on: Date.new(2027, 8, 31), term_repeats: true, amount: 36_500)

      expect(term(yearly).first_term_amount_cents(now: Time.utc(2027, 3, 3))).to eq(18_200) # 182 of 365 days left
    end

    it 'is the full price when a next_term buyer starts on the term after' do
      yearly = price(ends_on: Date.new(2027, 8, 31), term_repeats: true, short_first_term: 'next_term', min_days_left: 30)

      expect(term(yearly).first_term_amount_cents(now: Time.utc(2027, 8, 20))).to eq(36_500)
    end

    it 'reads the date in the platform zone' do
      # 02:00 UTC on September 1 is still August 31 in Newfoundland: one day left, not none.
      expect(term(season, zone: 'America/St_Johns').first_term_amount_cents(now: Time.utc(2027, 9, 1, 2))).to eq(100)
    end
  end

  describe 'rolling a late purchase into the next full term' do
    let(:late) { Time.utc(2027, 7, 2, 15) } # 61 days left, inside a 92-day window
    let(:early) { Time.utc(2027, 3, 3) }

    it 'is offered only with the window days or fewer left' do
      expect(term(rollover('rollover_full')).rollover_offered?(now: late)).to be(true)
      expect(term(rollover('rollover_full')).rollover_offered?(now: early)).to be(false)
      expect(term(rollover('prorated')).rollover_offered?(now: late)).to be(false)
    end

    it 'charges the full price once and ends with the next full term, when the steward chose full once' do
      rolling = term(rollover('rollover_full'))

      expect(rolling.first_term_amount_cents(now: late)).to eq(36_500)
      expect(rolling.end_at(anchor: late)).to eq(Time.utc(2028, 9, 1))
    end

    it 'charges the share of this term plus the full price, when the steward chose that' do
      rolling = term(rollover('rollover_prorated'))

      expect(rolling.first_term_amount_cents(now: late)).to eq(6100 + 36_500)
      expect(rolling.end_at(anchor: late)).to eq(Time.utc(2028, 9, 1))
    end

    it 'gives the short, prorated term to a buyer who declines' do
      rolling = term(rollover('rollover_full'))

      expect(rolling.first_term_amount_cents(now: late, rolled: false)).to eq(6100)
      expect(rolling.end_at(anchor: late, rolled: false)).to eq(Time.utc(2027, 9, 1))
    end

    it 'leaves an early buyer on the ordinary prorated term, and counts later ends from the rolled first end' do
      rolling = term(rollover('rollover_full'))

      expect(rolling.first_term_amount_cents(now: early)).to eq(18_200)
      expect(rolling.end_at(anchor: early)).to eq(Time.utc(2027, 9, 1))
      expect(rolling.end_at(anchor: late, index: 1)).to eq(Time.utc(2029, 9, 1))
    end
  end
end
