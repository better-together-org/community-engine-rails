# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::HazardAlertsPolicy do
  let(:host) { BetterTogether::Platform.find_by!(host: true) }

  before { Current.platform = host }

  it 'denies visitors and ordinary members' do
    member = create(:better_together_user, :confirmed)

    [nil, member].each do |user|
      expect(described_class.new(user, :hazard_alerts).index?).to be(false)
      expect(BetterTogether::HazardAlerts::SourcePolicy::Scope.new(user, BetterTogether::HazardAlerts::Source).resolve)
        .to be_empty
    end
  end
end
