# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # A scanning service reached by signed webhook. The server operator registers it in an initializer:
    #
    #   BetterTogether::ContentMonitoring.register_provider(
    #     BetterTogether::ContentMonitoring::WebhookProvider.new(
    #       name: 'local-scanner', hosting: :self_hosted,
    #       endpoint: 'https://scanner.example.org/scan', secret: ENV.fetch('SCANNER_SECRET')
    #     )
    #   )
    #
    # +hosting+ is the operator's statement of where the words go; nothing on the web can change it.
    class WebhookProvider
      HOSTINGS = %i[self_hosted third_party].freeze
      # How far a signed timestamp may be from now.
      TOLERANCE = 5.minutes

      attr_reader :name, :label

      def initialize(name:, endpoint:, secret:, hosting:, label: nil)
        raise ArgumentError, 'hosting must be :self_hosted or :third_party' unless HOSTINGS.include?(hosting)
        raise ArgumentError, 'secret must be at least 32 characters' if secret.to_s.length < 32

        @name = name.to_s
        @label = label || @name
        @endpoint = URI.parse(endpoint)
        @secret = secret
        @hosting = hosting
      end

      def self_hosted?
        @hosting == :self_hosted
      end

      # Sends the payload. Returns a verdict when the service answers at once, or nil when it will call back.
      def call(payload)
        response = post(payload.to_json)
        raise ProviderError, "#{name} answered #{response.code}" unless response.is_a?(Net::HTTPSuccess)

        verdict_in(response.body)
      rescue IOError, SystemCallError, SocketError, Timeout::Error, OpenSSL::SSL::SSLError,
             Net::HTTPBadResponse, Net::ProtocolError, Zlib::Error => e
        raise ProviderError, "#{name}: #{e.class}"
      end

      def signature(body, timestamp)
        OpenSSL::HMAC.hexdigest('sha256', @secret, "#{timestamp}.#{body}")
      end

      def authentic?(body, timestamp:, signature:)
        sent_at = Time.iso8601(timestamp.to_s)
        return false if (Time.current - sent_at).abs > TOLERANCE

        ActiveSupport::SecurityUtils.secure_compare(signature(body, timestamp), signature.to_s)
      rescue ArgumentError
        false
      end

      private

      def post(body)
        timestamp = Time.current.utc.iso8601
        request = Net::HTTP::Post.new(@endpoint.request_uri,
                                      'Content-Type' => 'application/json',
                                      'X-BT-Webhook-Event' => 'content_monitoring.scan',
                                      'X-BT-Webhook-Timestamp' => timestamp,
                                      'X-BT-Webhook-Signature' => signature(body, timestamp))
        request.body = body
        Net::HTTP.start(@endpoint.host, @endpoint.port, use_ssl: @endpoint.scheme == 'https',
                                                        open_timeout: 10, read_timeout: 30) do |http|
          http.request(request)
        end
      end

      def verdict_in(body)
        data = JSON.parse(body.to_s)
        data if data.is_a?(Hash) && data['verdict']
      rescue JSON::ParserError
        nil
      end
    end
  end
end
