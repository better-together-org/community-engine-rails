# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Billing::Periods, 'on a fixed date' do # rubocop:disable RSpec/SpecFilePathFormat, RSpec/DescribeMethod
  let(:price) do
    build_stubbed(:better_together_billing_price, kind: 'recurring', interval: 'year', interval_count: 1, term_end_kind: 'fixed_date',
                                                  term_ends_on: Date.new(2027, 8, 31), term_repeats: true)
  end
  let(:anchor) { Time.utc(2027, 3, 3, 12) }

  def at(kind, sequence, **) = described_class.public_send(:"#{kind}_at", anchor:, price:, sequence:, **)

  it 'begins the first period at the anchor and ends it on the date' do
    expect(at(:starts, 0)).to eq(anchor)
    expect(at(:ends, 0)).to eq(Time.utc(2027, 9, 1))
  end

  it 'begins each later period where the one before ended, and ends it a year on' do
    expect(at(:starts, 1)).to eq(Time.utc(2027, 9, 1))
    expect(at(:ends, 1)).to eq(Time.utc(2028, 9, 1))
  end

  it 'counts from a later anchor sequence' do
    expect(described_class.starts_at(anchor:, price:, sequence: 3, anchor_sequence: 3)).to eq(anchor)
    expect { described_class.starts_at(anchor:, price:, sequence: 1, anchor_sequence: 3) }.to raise_error(ArgumentError)
  end
end
