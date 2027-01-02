# frozen_string_literal: true

# A quiet job queue, so dashboard screenshots show counts instead of the loading placeholder.
module HostJobsSnapshotHelper
  def stub_host_jobs_summary
    allow(BetterTogether::HostJobs::Summary).to receive(:call) do
      BetterTogether::HostJobs::Summary::Snapshot.new(
        available: true, failed: 0, retrying: 0, dead: 0, scheduled: 0, enqueued: 0, queues: [], longest_latency: 0.0,
        busy: 0, stalled: 0, processes: 1, stalled_after: 10.minutes, fetched_at: Time.current
      )
    end
  end
end
