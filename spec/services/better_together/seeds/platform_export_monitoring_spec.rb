# frozen_string_literal: true

require 'rails_helper'

# AC-S3, AC-X4: the watch list travels in seed packets, and planting it sets nothing off.
RSpec.describe BetterTogether::Seeds::PlatformExport, :no_auth do
  let(:source) { create(:better_together_platform) }
  let(:target) { create(:better_together_platform) }
  let(:export_dir) { Dir.mktmpdir('seed-monitoring') }
  let(:export_path) { File.join(export_dir, 'out') }

  before { create(:better_together_monitoring_rule, platform: source, value: 'lottery', severity: 'high') }
  after { FileUtils.rm_rf(export_dir) }

  it 'plants the rules once, with their settings', :aggregate_failures do
    Current.set(platform: source) { described_class.call(platform: source, destination: export_path) }
    reports = Array.new(2) { BetterTogether::Seeds::Plant.call(path: export_path, platform: target, apply: true) }

    expect(reports.flat_map { |report| Array(report[:errors]) }).to be_empty
    planted = BetterTogether::MonitoringRule.where(platform_id: target.id)
    expect(planted.map { |rule| [rule.value, rule.severity] }).to eq([%w[lottery high]])
  end
end
