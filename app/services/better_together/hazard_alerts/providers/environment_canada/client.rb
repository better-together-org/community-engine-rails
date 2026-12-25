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

          # Offset paging can skip a feature if the feed changes between pages, so the answer
          # is complete only if the total held still and that many distinct features arrived.
          #
          # @return [Array(Array<Hash>, Boolean)] the features and whether that is all of them
          def fetch(province: nil)
            features = []
            totals = []
            MAX_PAGES.times do
              batch, total = page(province, features.size)
              features.concat(batch)
              totals << total
              break if batch.empty? || features.size >= total
            end
            [features, complete?(features, totals)]
          end

          private

          def complete?(features, totals)
            totals.uniq.one? && features.map { |feature| feature['id'] || feature }.uniq.size >= totals.first
          end

          def page(province, offset)
            params = { f: 'json', limit: PAGE_SIZE, offset:, province: }.compact
            body = JSON.parse(@http.get(URL, params:))
            [body.fetch('features'), Integer(body.fetch('numberMatched'))]
          rescue JSON::ParserError, KeyError, TypeError, ArgumentError => e
            raise Base::Error, "Unreadable alert feed: #{e.message}"
          end
        end
      end
    end
  end
end
