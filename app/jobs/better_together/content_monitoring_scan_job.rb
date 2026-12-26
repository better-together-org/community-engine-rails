# frozen_string_literal: true

module BetterTogether
  # Sends one scan to its provider. The payload is the words and an opaque reference, nothing about
  # who wrote them. A provider that stays unreachable leaves the scan marked unscanned; nothing is held for that.
  class ContentMonitoringScanJob < ApplicationJob
    queue_as :webhooks

    retry_on BetterTogether::ContentMonitoring::ProviderError, wait: :polynomially_longer, attempts: 5 do |job, error|
      BetterTogether::MonitoringScan.status_pending.where(id: job.arguments.first).find_each(&:status_unscanned!)
      Rails.logger.warn("Content monitoring scan #{job.arguments.first} left unscanned: #{error.message}")
    end

    def perform(scan_id)
      scan = BetterTogether::MonitoringScan.find_by(id: scan_id)
      return unless scan&.awaiting_verdict?

      Current.platform = scan.platform
      # Asked again here, so a withdrawn consent or a record since made private stops the send.
      provider = BetterTogether::ContentMonitoring::Dispatch.provider_for(scan.platform, scan.scannable)
      text = current_text(scan)
      # The record may be gone, the platform may have chosen otherwise, or the words changed. Such a scan
      # can never be answered, so it goes; the same words saved again are sent afresh.
      return keep_for_publication(scan) unless text && provider&.name == scan.provider

      submit(scan, provider, text)
    end

    private

    # A post moved to a later time waits for it; anything else can no longer be sent.
    def keep_for_publication(scan)
      record = scan.scannable
      return if record && BetterTogether::ContentMonitoring::Dispatch.provider_for(scan.platform, record, scheduled: true)

      scan.destroy
    end

    def current_text(scan)
      text = scan.scannable&.monitored_text
      text if text && Digest::SHA256.hexdigest(text) == scan.digest
    end

    def submit(scan, provider, text)
      # Marks the time of this send, also when already pending, so the next retry waits its hour.
      scan.update!(status: 'pending', updated_at: Time.current)
      verdict = provider.call('reference' => scan.id, 'text' => text)
      BetterTogether::ContentMonitoring::Verdict.apply(scan, verdict) if verdict
    end
  end
end
