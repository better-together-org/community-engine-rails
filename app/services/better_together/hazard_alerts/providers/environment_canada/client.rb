# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    module Providers
      class EnvironmentCanada
        # Pages through the weather-alerts collection, saying whether it got everything.
        class Client
          URL = 'https://api.weather.gc.ca/collections/weather-alerts/items'
          PAGE_SIZE = 500
          MAX_PAGES = 10

          def initialize(http: BetterTogether::Weather::Http.new)
            @http = http
          end

          # @return [Array(Array<Hash>, Boolean)] the features and whether that is all of them
          def fetch(province: nil)
            features = []
            MAX_PAGES.times do
              body = page(province, features.size)
              batch = body.fetch('features')
              features.concat(batch)
              return [features, true] if features.size >= body.fetch('numberMatched')
              break if batch.empty?
            end
            [features, false]
          end

          private

          def page(province, offset)
            params = { f: 'json', limit: PAGE_SIZE, offset:, province: province.presence }.compact
            JSON.parse(@http.get(URL, params:))
          rescue JSON::ParserError, KeyError => e
            raise Base::Error, "Unreadable alert feed: #{e.message}"
          end
        end
      end
    end
  end
end
