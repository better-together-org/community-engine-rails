# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Geography::SettlementStatus do
  let(:settlement) { create(:geography_settlement) }

  def status(attrs = {})
    create(:geography_settlement_status, settlement:, valid_from: '1950-01-01', valid_to: '1999-12-31', **attrs)
  end

  it 'resolves the status in force on a date, from the database or preloaded rows', :aggregate_failures do
    old = status(municipal_status: 'village')
    current = status(municipal_status: 'town', valid_from: '2000-01-01', valid_to: nil)

    expect(settlement.status_on(Date.new(1980, 6, 1))).to eq(old)
    expect(settlement.current_status).to eq(current)
    expect(settlement.tap { |record| record.statuses.load }.current_status).to eq(current)
  end

  it 'has no current status once the only one has expired' do
    status

    expect(settlement.current_status).to be_nil
  end

  it 'includes both the first and last day of a status', :aggregate_failures do
    record = status

    expect(settlement.status_on(Date.new(1950, 1, 1))).to eq(record)
    expect(settlement.status_on(Date.new(1999, 12, 31))).to eq(record)
    expect(settlement.status_on(Date.new(2000, 1, 1))).to be_nil
  end

  it 'breaks a tie on the start date by the newest record, the same way when preloaded', :aggregate_failures do
    newer = status(municipal_status: 'town', created_at: 1.day.ago)
    status(municipal_status: 'village', created_at: 2.days.ago)
    date = Date.new(1980, 6, 1)

    expect(settlement.status_on(date)).to eq(newer)
    expect(settlement.tap { |record| record.statuses.load }.status_on(date)).to eq(newer)
  end

  it 'treats a status with no dates as always in force' do
    open_ended = status(valid_from: nil, valid_to: nil)

    expect(settlement.status_on(Date.new(2001, 1, 1))).to eq(open_ended)
  end

  it 'prefers a dated status to one with no recorded start' do
    status(valid_from: nil, valid_to: nil)
    dated = status(valid_from: '1990-01-01', valid_to: nil)

    expect(settlement.current_status).to eq(dated)
  end

  it 'rejects an unknown status and a reversed range', :aggregate_failures do
    expect(build(:geography_settlement_status, municipal_status: 'reserve')).not_to be_valid
    expect(build(:geography_settlement_status, valid_from: '2020-01-01', valid_to: '2019-01-01')).not_to be_valid
  end

  it 'accepts statuses a host adds, and counts them as incorporated only when listed', :aggregate_failures do
    allow(BetterTogether).to receive(:settlement_municipal_statuses).and_return(%w[town reserve])

    record = build(:geography_settlement_status, municipal_status: 'reserve')

    expect(record).to be_valid
    expect(record).not_to be_incorporated
    expect(build(:geography_settlement_status)).to be_incorporated
  end
end
