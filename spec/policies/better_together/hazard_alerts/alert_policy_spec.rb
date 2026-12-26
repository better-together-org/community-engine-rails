# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::HazardAlerts::AlertPolicy do
  let!(:alert) { create(:hazard_alerts_alert) }

  def visible = described_class::Scope.new(nil, BetterTogether::HazardAlerts::Alert).resolve

  it 'shows a current alert to anyone' do
    expect(described_class.new(nil, alert).show?).to be(true)
    expect(visible).to eq([alert])
  end

  it 'hides the alerts of a source that was switched off' do
    alert.source.update!(enabled: false)

    expect(described_class.new(nil, alert.reload).show?).to be(false)
    expect(visible).to be_empty
  end
end
