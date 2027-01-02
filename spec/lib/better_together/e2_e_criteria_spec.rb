# frozen_string_literal: true

require 'rails_helper'

# Every story in the MVP 1 exit criteria (docs/billing/mvp_definition.md) has a browser spec in spec/e2e tagged
# with its id. Adding a story there without a spec fails here.
RSpec.describe BetterTogether::E2E do
  let(:root) { BetterTogether::Engine.root }

  let(:required) do
    table = root.join('docs/billing/mvp_definition.md').read[/## MVP 1 exit criteria.*?(?=\n## )/m]
    table.lines.grep(/\A\|/).flat_map { |line| line.split('|')[2].to_s.scan(/\b(P\d+|\d+\.\d+)(?: to (\d+\.\d+))?/) }
         .flat_map { |first, last| story_range(first, last) }
  end

  let(:tagged) do
    root.glob('spec/e2e/**/*_spec.rb').flat_map { |file| file.read.scan(/story: %w\[([^\]]+)\]/).flatten.flat_map(&:split) }
  end

  def story_range(first, last)
    return [first] unless last

    epic = first.split('.').first
    (first.split('.').last.to_i..last.split('.').last.to_i).map { |number| "#{epic}.#{number}" }
  end

  it 'finds the stories in the definition' do
    expect(required).to include('0.1', '4.7', '4.12', 'P12')
  end

  it 'has a browser spec for every MVP 1 story, and for the safety and operability criteria' do
    expect((required + %w[safety operability]).uniq - tagged).to eq([])
  end
end
