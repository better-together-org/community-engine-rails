# frozen_string_literal: true

require 'rails_helper'
require 'open3'
require 'tmpdir'

RSpec.describe 'bin/ci-spec-shards' do # rubocop:disable RSpec/DescribeClass
  let(:script) { BetterTogether::Engine.root.join('bin/ci-spec-shards').to_s }

  def files_for(kind, dir)
    out, status = Open3.capture2('python3', script, '1', '1', '--kind', kind, chdir: dir)
    expect(status).to be_success
    out.split
  end

  def write_specs(dir, specs)
    specs.each do |path, source|
      FileUtils.mkdir_p(File.dirname(File.join(dir, path)))
      File.write(File.join(dir, path), source)
    end
  end

  it 'lists journeys in the journey kind only' do
    Dir.mktmpdir do |dir|
      write_specs(dir, 'spec/models/a_spec.rb' => '', 'spec/journeys/x/b_spec.rb' => "describe 'b', :js do\nend\n")

      expect(files_for('journey', dir)).to eq(['spec/journeys/x/b_spec.rb'])
      expect(files_for('other', dir)).to eq(['spec/models/a_spec.rb'])
      expect(files_for('all', dir)).to eq(['spec/models/a_spec.rb'])
      expect(files_for('browser', dir)).to be_empty
    end
  end

  it 'prints an empty list when there are no journeys' do
    Dir.mktmpdir do |dir|
      write_specs(dir, 'spec/models/a_spec.rb' => '')

      expect(files_for('journey', dir)).to be_empty
    end
  end
end
