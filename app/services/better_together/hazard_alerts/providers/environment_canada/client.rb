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

          # Offset paging can skip a feature if the feed changes between pages, so several pages
          # are complete only if the total held still and that many distinct alerts arrived.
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
            return features.size >= totals.first if totals.one?

            totals.uniq.one? && features.map { |feature| identity(feature) }.uniq.size >= totals.first
          end

          # A republished alert has a new id, so it is counted by zone and code. An ended entry
          # can sit beside an active one for the same pair, so the two are counted apart.
          def identity(feature)
            zone, code, status = (feature['properties'] || {}).values_at('feature_id', 'alert_code', 'status_en')
            zone && code ? [zone, code, status == 'ended'] : feature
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
