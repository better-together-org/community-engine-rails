# frozen_string_literal: true

require 'rails_helper'

# A date-only event starts at 00:00 but is not over until its last day is.
RSpec.describe BetterTogether::Event do
  describe '.upcoming' do
    let(:event) do
      create(:better_together_event, date_precision: 'day', starts_at: Time.current, ends_at: Time.current,
                                     timezone: 'UTC')
    end

    it 'stays upcoming, and not past, on its own day', :aggregate_failures do
      event

      travel_to(Time.current.utc.end_of_day - 1.minute) do
        expect(described_class.upcoming).to include(event)
        expect(described_class.where(described_class.past_occurrence_condition)).not_to include(event)
      end
    end

    it 'is past once its day is over', :aggregate_failures do
      event

      travel_to(2.days.from_now) do
        expect(described_class.upcoming).not_to include(event)
        expect(described_class.where(described_class.past_occurrence_condition)).to include(event)
      end
    end
  end
end
