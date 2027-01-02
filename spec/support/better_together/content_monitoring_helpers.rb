# frozen_string_literal: true

# Registers a stand-in scanning service and has the platform choose it.
module ContentMonitoringHelpers
  SCANNER_ENDPOINT = 'https://scanner.example.test/scan'

  def choose_scanner(platform, hosting: :third_party, name: 'outside')
    BetterTogether::ContentMonitoring.register_provider(
      BetterTogether::ContentMonitoring::WebhookProvider.new(name:, label: 'Example Scanning', hosting:,
                                                             endpoint: SCANNER_ENDPOINT, secret: 's' * 32)
    )
    platform.update!(content_monitoring_provider: name)
  end
end

RSpec.configure do |config|
  config.include ContentMonitoringHelpers
end
