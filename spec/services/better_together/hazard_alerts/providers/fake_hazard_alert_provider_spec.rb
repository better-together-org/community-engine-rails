# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FakeHazardAlertProvider do
  let(:provider) { described_class.new }
  let(:scope) { BetterTogether::HazardAlerts::Providers::Scope.new(points: [], area_codes: []) }

  before { provider_returns(alert_data('a', geometry: square(0, 0))) }

  it_behaves_like 'a hazard alert provider'
end
