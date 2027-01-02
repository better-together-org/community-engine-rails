# frozen_string_literal: true

module BetterTogether
  # Where a scanning provider posts its verdicts. Only a fresh signature made with that provider's secret
  # is accepted, and each scan takes one verdict.
  class ContentMonitoringCallbacksController < ActionController::API
    # A verdict is a reference and a few words; anything larger is refused before it is hashed.
    MAX_BODY = 64.kilobytes

    def create
      return head(413) if request.content_length.to_i > MAX_BODY

      return head(:unauthorized) unless provider && signed?

      scan = scan_named_in_body
      return head(:not_found) unless scan

      Current.platform = scan.platform
      BetterTogether::ContentMonitoring::Verdict.apply(scan, verdict_data)
      head :ok
    end

    private

    def provider
      @provider ||= BetterTogether::ContentMonitoring.providers.find { |known| known.name == params[:provider] }
    end

    def signed?
      provider.authentic?(request.raw_post, timestamp: request.headers['X-BT-Webhook-Timestamp'],
                                            signature: request.headers['X-BT-Webhook-Signature'])
    end

    def scan_named_in_body
      return unless verdict_data

      BetterTogether::MonitoringScan.find_by(id: verdict_data['reference'], provider: provider.name)
    end

    def verdict_data
      return @verdict_data if defined?(@verdict_data)

      data = JSON.parse(request.raw_post)
      @verdict_data = (data if data.is_a?(Hash))
    rescue JSON::ParserError
      @verdict_data = nil
    end
  end
end
