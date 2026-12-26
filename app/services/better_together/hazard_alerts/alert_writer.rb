# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Applies one normalized alert to its stored row, noting what changed.
    class AlertWriter
      COPIED = %i[category event_code severity urgency certainty level_key default_language official_url
                  issued_at effective_at ends_at expires_at].freeze

      def initialize(source, now:, events:)
        @source = source
        @now = now
        @events = events
      end

      # Returns nil, or why this alert could not be applied. A failure rolls back only itself.
      def call(row, data)
        Alert.transaction(requires_new: true) do
          if data.active
            upsert(row, data)
          elsif row
            close(row)
          end
        end
        nil
      rescue StandardError => e
        "#{data.external_key}: #{e.class}: #{e.message}"
      end

      def close(row)
        row.update!(ended_at: @now)
        @events << ['ended', row]
      end

      private

      def upsert(row, data)
        row ||= @source.alerts.new(external_key: data.external_key)
        assign(row, data)
        checksum = data.geometry && Digest::SHA256.hexdigest(data.geometry.to_json)
        event = event_for(row, checksum)
        save(row, data.geometry, checksum)
        @events << [event, row] if event
      end

      def assign(row, data)
        row.assign_attributes(COPIED.index_with { |name| data.public_send(name) })
        row.texts = data.texts.deep_stringify_keys
        row.area_codes = data.area_codes.map(&:to_s)
        row.last_seen_at = @now
      end

      def event_for(row, checksum)
        return 'issued' if row.new_record?

        'updated' if row.changed.excluding('last_seen_at').any? || row.area_checksum != checksum
      end

      # The polygon is written when it is new or different, or an earlier write left none.
      def save(row, geometry, checksum)
        area_changed = row.new_record? || row.area_checksum != checksum || (geometry && row.area.nil?)
        row.area_checksum = checksum
        row.save!
        write_area(row, geometry) if area_changed
      end

      # An unreadable polygon leaves the warning stored without an area; save tries it again.
      def write_area(row, geometry)
        Alert.transaction(requires_new: true) { row.write_area!(geometry) }
      rescue ActiveRecord::StatementInvalid => e
        Rails.logger.warn("[HazardAlerts] unusable polygon source=#{@source.identifier} #{row.external_key}: #{e.message}")
        Alert.where(id: row.id).update_all(area: nil)
      end
    end
  end
end
