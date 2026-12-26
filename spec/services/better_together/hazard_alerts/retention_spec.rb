# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::HazardAlerts::Retention do
  let!(:old_ended) { create(:hazard_alerts_alert, ended_at: 91.days.ago) }
  let!(:old_expired) { create(:hazard_alerts_alert, expires_at: 91.days.ago) }
  let!(:recent) { create(:hazard_alerts_alert, ended_at: 1.day.ago) }
  let!(:open_alert) { create(:hazard_alerts_alert) }

  it 'keeps an expired alert the feed still lists' do
    listed = create(:hazard_alerts_alert, expires_at: 91.days.ago, last_seen_at: 1.minute.ago)

    described_class.new.call

    expect(listed.reload).to be_present
  end

  it 'deletes only alerts long over' do
    expect(described_class.new.call).to include(deleted_count: 2)
    expect(BetterTogether::HazardAlerts::Alert.all).to contain_exactly(recent, open_alert)
  end

  it 'deletes nothing on a dry run' do
    expect(described_class.new(dry_run: true).call).to include(eligible_count: 2, deleted_count: 0)
  end
end
