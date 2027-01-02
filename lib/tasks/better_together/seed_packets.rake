# frozen_string_literal: true

namespace :better_together do # rubocop:disable Metrics/BlockLength
  namespace :seeds do
    run_packet = lambda do |apply|
      path = ENV.fetch('PACKET') { abort 'PACKET=/path/to/packet-directory is required' }
      identifier = ENV.fetch('PLATFORM') { abort 'PLATFORM=<platform identifier> is required' }
      platform = BetterTogether::Platform.find_by(identifier:) || abort("No platform with identifier #{identifier}")
      report = BetterTogether::Seeds::Plant.call(path:, platform:, apply:, restrict_sources: true,
                                                 require_signature: ENV['REQUIRE_SIGNATURE'] == '1')
      puts JSON.pretty_generate(report)
      exit(1) if report[:errors].any?
    end

    desc 'Dry run: plan a seed packet (PACKET=dir PLATFORM=identifier). Writes nothing.'
    task plan: :environment do
      run_packet.call(false)
    end

    desc 'Plant a seed packet (PACKET=dir PLATFORM=identifier). Dry run unless APPLY=1. REQUIRE_SIGNATURE=1 rejects unsigned packets.'
    task plant: :environment do
      run_packet.call(ENV['APPLY'] == '1')
    end

    desc 'Full export, private content and personal data included (PLATFORM=identifier OUT=empty-dir [PEOPLE=0]).' # rubocop:disable Layout/LineLength
    task export: :environment do # rubocop:disable Metrics/BlockLength
      identifier = ENV.fetch('PLATFORM') { abort 'PLATFORM=<platform identifier> is required' }
      out = ENV.fetch('OUT') { abort 'OUT=/path/to/empty-directory is required' }
      platform = BetterTogether::Platform.find_by(identifier:) || abort("No platform with identifier #{identifier}")
      result = BetterTogether::Seeds::PlatformExport.call(platform:, destination: out, include_people: ENV['PEOPLE'] != '0')
      Rails.logger.info("[seeds] full export of #{platform.identifier} to #{result.path}: #{result.counts}")
      puts JSON.pretty_generate(path: result.path, counts: result.counts, warnings: result.warnings)
    end
  end
end
