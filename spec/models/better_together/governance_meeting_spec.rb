# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::GovernanceMeeting do
  subject(:meeting) { create(:better_together_governance_meeting) }

  it 'takes its date from the event, in the event time zone' do
    event = create(:better_together_event, starts_at: Time.utc(2026, 3, 2, 1), ends_at: Time.utc(2026, 3, 2, 3),
                                           timezone: 'America/St_Johns')

    meeting.assign_attributes(event:)
    meeting.save!(context: :keeping)

    expect(meeting.held_on).to eq(Date.new(2026, 3, 1))
  end

  it 'keeps its date when the event is deleted', :aggregate_failures do
    held_on = meeting.held_on

    meeting.event.destroy!

    expect(meeting.reload.event).to be_nil
    expect(meeting.held_on).to eq(held_on)
  end

  it 'needs an event when someone records it, but not when history is loaded', :aggregate_failures do
    history = build(:better_together_governance_meeting, event: nil, held_on: Date.new(2020, 1, 1))

    expect(history).to be_valid
    expect(history.valid?(:recording)).to be(false)
  end

  it 'moves its date with a new event only when a keeper edits it', :aggregate_failures do
    meeting.update!(held_on: Date.new(2021, 6, 1))
    event = create(:better_together_event, platform: meeting.platform, starts_at: Time.utc(2022, 7, 2, 18),
                                           ends_at: Time.utc(2022, 7, 2, 20))

    meeting.assign_attributes(event:, held_on: Date.new(2021, 6, 1))
    meeting.valid?
    expect(meeting.held_on).to eq(Date.new(2021, 6, 1))

    meeting.valid?(:keeping)
    expect(meeting.held_on).to eq(Date.new(2022, 7, 2))
  end

  it 'keeps one meeting of a kind per day for a body' do
    again = build(:better_together_governance_meeting, body: meeting.body, event: nil, held_on: meeting.held_on)

    expect(again).not_to be_valid
  end

  it 'refuses links to another platform' do
    meeting.minutes_page = build(:better_together_page, platform: create(:better_together_platform))

    expect(meeting).not_to be_valid
  end

  it 'reports quorum only when both numbers are known', :aggregate_failures do
    expect(meeting.quorum_outcome).to eq(:unknown)
    meeting.assign_attributes(attendance_count: 4, quorum_required: 5)
    expect(meeting.quorum_outcome).to eq(:missed)
    meeting.attendance_count = 5
    expect(meeting.quorum_outcome).to eq(:met)
  end

  it 'refuses a head count that is negative or impossibly large', :aggregate_failures do
    meeting.attendance_count = -1
    expect(meeting).not_to be_valid
    meeting.attendance_count = 99_999_999_999
    expect(meeting).not_to be_valid
  end
end
