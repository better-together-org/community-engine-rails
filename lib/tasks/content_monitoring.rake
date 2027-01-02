# frozen_string_literal: true

namespace :better_together do
  namespace :content_monitoring do
    desc 'Queue again the scans a provider has not answered, for a week. Run from the host scheduler, e.g. hourly.'
    task retry_unscanned: :environment do
      scans = BetterTogether::MonitoringScan
      unanswered = scans.status_unscanned.or(scans.status_pending.where(updated_at: ...1.hour.ago))
      queued = 0
      unanswered.where(created_at: 7.days.ago..).select(:id).find_each do |scan|
        BetterTogether::ContentMonitoringScanJob.perform_later(scan.id)
        queued += 1
      end
      puts "Queued #{queued} scans"
    end

    desc 'Check existing content of one platform. Watch list only; PROVIDER=1 also asks a self-hosted provider.'
    task :backfill, [:platform] => :environment do |_task, args|
      platform = BetterTogether::Platform.friendly.find(args.fetch(:platform))
      result = BetterTogether::ContentMonitoring::Backfill.call(platform:, provider: ENV['PROVIDER'] == '1')
      puts "Checked #{result[:checked]} records, #{result[:failed]} failed"
    end
  end
end
