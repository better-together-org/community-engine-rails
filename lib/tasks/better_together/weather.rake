# frozen_string_literal: true

namespace :better_together do
  namespace :weather do
    desc 'Create weather sources and locations from a YAML file (FILE=config/weather/sources.yml); ' \
         'dry run unless APPLY=1'
    task load: :environment do
      path = Rails.root.join(ENV.fetch('FILE', 'config/weather/sources.yml'))
      abort "No weather file at #{path}" unless path.file?

      apply = ENV['APPLY'] == '1'
      result = BetterTogether::Weather::LoadLocations.new(config: YAML.safe_load_file(path), apply:).call
      puts "#{apply ? 'Applied' : 'Dry run (set APPLY=1 to write)'}: created=#{result.created.size} " \
           "existing=#{result.existing.size}"
      puts "Created: #{result.created.join(', ')}" if result.created.any?
      puts "No settlement for: #{result.missing_settlements.join(', ')}" if result.missing_settlements.any?
    end
  end
end
