# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::HazardAlerts::LoadSources do
  let!(:settlement) { create(:geography_settlement) }
  let(:config) do
    { 'feed' => { 'provider' => 'fake',
                  'coverages' => { settlement.identifier => { 'area_codes' => ['z1'] }, 'nowhere' => {} } } }
  end

  def load(apply: true) = described_class.new(config:, apply:).call

  it 'only reports on a dry run' do
    result = load(apply: false)

    expect(result.created).to eq(['feed', "feed:#{settlement.identifier}"])
    expect(result.missing_settlements).to eq(['nowhere'])
    expect(BetterTogether::HazardAlerts::Source.count).to eq(0)
  end

  it 'creates once and leaves existing rows alone' do
    load
    result = load

    expect(result.existing).to eq(["feed:#{settlement.identifier}"])
    expect(BetterTogether::HazardAlerts::Coverage.sole.area_codes).to eq(['z1'])
  end

  it 'fills blank area codes but never replaces set ones' do
    load
    coverage = BetterTogether::HazardAlerts::Coverage.sole
    coverage.update!(area_codes: [])

    expect(load.updated.size).to eq(1)
    coverage.reload.update!(area_codes: ['kept'])
    load

    expect(coverage.reload.area_codes).to eq(['kept'])
  end

  it 'reports an unknown provider on a dry run' do
    config['feed']['provider'] = 'nope'

    expect { load(apply: false) }.to raise_error(ActiveRecord::RecordInvalid)
  end
end
