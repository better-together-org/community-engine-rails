# frozen_string_literal: true

namespace :better_together do
  namespace :platforms do
    desc 'List abandoned new-platform wizard drafts (placeholder host, no members, older than DAYS, default 14). Removes them only with APPLY=1.'
    task cleanup_drafts: :environment do
      days = (ENV['DAYS'] || BetterTogether::NewPlatformDraftCleanupJob::RETENTION.in_days).to_i.days
      dry_run = ENV['APPLY'] != '1'
      identifiers = BetterTogether::NewPlatformDraftCleanupJob.perform_now(dry_run:, older_than: days)
      puts "#{dry_run ? 'Would remove' : 'Removed'} #{identifiers.size} abandoned draft platform(s)"
      identifiers.each { |identifier| puts "  #{identifier}" }
    end
  end
end
