# frozen_string_literal: true

require 'rails_helper'
require 'yaml'
require_relative 'journey_specs_contract_spec'

# Browser specs reach pages by clicking visible links, so a view nobody can navigate to fails its spec.
# Direct visits that predate this rule are counted per file in direct_visit_baseline.yml.
# The counts only go down: never add to them, and lower them when you replace a visit with clicks.
RSpec.describe 'direct visits in browser specs' do # rubocop:disable RSpec/DescribeClass
  let(:root) { BetterTogether::Engine.root }
  let(:baseline) { YAML.safe_load_file(root.join('spec/lint/better_together/direct_visit_baseline.yml')) }

  it 'are not added to new or existing specs' do
    paths = Dir[root.join('spec/**/*.rb')].map { |path| path.delete_prefix("#{root}/") }
    paths.reject! { |path| path.start_with?('spec/dummy/', 'spec/journeys/') }

    problems = paths.filter_map do |path|
      lines = JourneySpecContract.direct_visits(root.join(path).read)
      allowed = baseline.fetch(path, 0)
      "#{path}: #{lines.size} direct visits, #{allowed} allowed (lines #{lines.join(', ')})" if lines.size > allowed
    end

    expect(problems).to be_empty, <<~MESSAGE
      Start at the home page or host dashboard and click your way to the view (docs/development/stakeholder_journeys.md).
      If no visible link leads there, that is a fault in the product, not in the spec.
      #{problems.join("\n")}
    MESSAGE
  end

  it 'counts deep links, not the home page, the :visit symbol or a variable named visit' do
    source = <<~RUBY
      visit better_together.home_page_path(locale:)
      respond_to?(:visit)
      page.visit posts_path
      visit '/en/events'
      visit = build(:visit)
      expect(visit).to be_valid
      visit.save!
    RUBY

    expect(JourneySpecContract.direct_visits(source)).to eq([3, 4])
  end
end
