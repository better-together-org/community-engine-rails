# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::GovernanceMeeting do
  subject(:meeting) { create(:better_together_governance_meeting) }

  it 'takes its date from the event, in the event time zone' do
    event = create(:better_together_event, starts_at: Time.utc(2026, 3, 2, 1), ends_at: Time.utc(2026, 3, 2, 3),
                                           timezone: 'America/St_Johns')

    meeting.update!(event:)

    expect(meeting.held_on).to eq(Date.new(2026, 3, 1))
  end

  it 'keeps its date when the event is deleted', :aggregate_failures do
    held_on = meeting.held_on

    meeting.event.destroy!

    expect(meeting.reload.event).to be_nil
    expect(meeting.held_on).to eq(held_on)
  end

  it 'needs an event to be recorded' do
    expect(build(:better_together_governance_meeting, event: nil)).not_to be_valid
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

  it 'refuses a negative head count' do
    meeting.attendance_count = -1

    expect(meeting).not_to be_valid
  end
end
