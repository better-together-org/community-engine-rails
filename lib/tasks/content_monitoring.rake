# frozen_string_literal: true

namespace :better_together do
  namespace :content_monitoring do
    desc 'Queue again the scans a provider never answered. Run from the host scheduler, for example hourly.'
    task retry_unscanned: :environment do
      scans = BetterTogether::MonitoringScan
      unanswered = scans.status_unscanned.or(scans.status_pending.where(updated_at: ...1.hour.ago))
      ids = unanswered.pluck(:id)
      ids.each { |id| BetterTogether::ContentMonitoringScanJob.perform_later(id) }
      puts "Queued #{ids.size} scans"
    end
  end
end
