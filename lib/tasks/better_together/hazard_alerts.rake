# frozen_string_literal: true

namespace :better_together do
  namespace :hazard_alerts do
    desc 'Create alert sources and coverages from a YAML file (FILE=config/hazard_alerts/sources.yml); ' \
         'dry run unless APPLY=1'
    task load: :environment do
      path = Rails.root.join(ENV.fetch('FILE', 'config/hazard_alerts/sources.yml'))
      abort "No hazard alert file at #{path}" unless path.file?

      apply = ENV['APPLY'] == '1'
      result = BetterTogether::HazardAlerts::LoadSources.new(config: YAML.safe_load_file(path), apply:).call
      puts "#{apply ? 'Applied' : 'Dry run (set APPLY=1 to write)'}: created=#{result.created.size} " \
           "updated=#{result.updated.size} existing=#{result.existing.size}"
      puts "Created: #{result.created.join(', ')}" if result.created.any?
      puts "Area codes filled: #{result.updated.join(', ')}" if result.updated.any?
      puts "No settlement for: #{result.missing_settlements.join(', ')}" if result.missing_settlements.any?
    end
  end
end
