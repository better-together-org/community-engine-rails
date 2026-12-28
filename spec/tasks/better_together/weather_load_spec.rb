# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'better_together:weather:load rake task', type: :task do
  let(:task) { Rake::Task['better_together:weather:load'] }
  let!(:settlement) { create(:geography_settlement, identifier: 'weather-town') }
  let(:file) { Tempfile.new(['weather', '.yml']) }

  before do
    Rails.application.load_tasks unless Rake::Task.task_defined?('better_together:weather:load')
    file.write(<<~YAML)
      environment_canada:
        adapter: environment_canada
        locations:
          weather-town: { external_ref: NL/s0000221, time_zone: America/St_Johns }
          no-such-town: { external_ref: NL/s0000999, time_zone: America/St_Johns }
    YAML
    file.close
    task.reenable
  end

  after { file.unlink }

  def run(apply: false)
    stub_const('ENV', ENV.to_h.merge('FILE' => file.path, 'APPLY' => (apply ? '1' : nil)).compact)
    task.reenable
    task.invoke
  end

  it 'reports what it would create and writes nothing by default', :aggregate_failures do
    expect { run }.to output(/Dry run.*created=1 existing=0.*No settlement for: no-such-town/m).to_stdout
    expect(BetterTogether::Weather::Location.count).to eq(0)
  end

  it 'creates the source and location once', :aggregate_failures do
    expect { run(apply: true) }.to output(/Applied: created=1/).to_stdout
    expect { run(apply: true) }.to output(/created=0 existing=1/).to_stdout
    expect(BetterTogether::Weather::Location.sole.settlement).to eq(settlement)
  end

  it 'rejects an adapter that is not registered, even in a dry run' do
    File.write(file.path, "odd:\n  adapter: nowhere\n  locations: {}\n")

    expect { run }.to raise_error(ActiveRecord::RecordInvalid)
  end
end
