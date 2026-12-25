# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Makes the stored alerts match what one source reports now. A failed or
    # incomplete fetch records the error and changes nothing, so an alert is never
    # removed because we could not reach the service.
    class RefreshSource
      EVENT_SUFFIX = 'hazard_alerts.better_together'
      COPIED = %i[category event_code severity urgency certainty level_key default_language official_url
                  issued_at effective_at ends_at expires_at].freeze

      def self.call(source, now: Time.current)
        new(source, now:).call
      end

      def initialize(source, now: Time.current)
        @source = source
        @now = now
        @events = []
      end

      def call
        result = fetch
        return unless result

        store(result.alerts)
        publish
        true
      end

      private

      # Any provider failure, including a bug in a host's own adapter, leaves stored alerts alone.
      def fetch
        result = @source.provider.fetch(scope)
        return result if result.complete

        fail_with('the response was incomplete')
      rescue StandardError => e
        fail_with("#{e.class}: #{e.message}")
      end

      def fail_with(message)
        Rails.logger.warn("[HazardAlerts] refresh failed source=#{@source.identifier} #{message}")
        @source.record_error!(message, now: @now)
        nil
      end

      def scope
        coverages = @source.coverages.includes(settlement: :space).to_a
        Providers::Scope.new(points: coverages.filter_map(&:point), area_codes: coverages.flat_map(&:area_codes).uniq)
      end

      def store(alerts)
        @source.with_lock do
          open_rows = @source.alerts.open.index_by(&:external_key)
          alerts.index_by(&:external_key).each do |key, data|
            data.active ? upsert(open_rows.delete(key), data) : nil
          end
          # What is left was reported ended or is no longer listed.
          open_rows.each_value { |row| close(row) }
          @source.record_success!(now: @now)
        end
      end

      def upsert(row, data)
        row ||= @source.alerts.new(external_key: data.external_key)
        assign(row, data)
        checksum = data.geometry && Digest::SHA256.hexdigest(data.geometry.to_json)
        event = event_for(row, checksum)
        save(row, data.geometry, checksum)
        @events << [event, row] if event
      end

      # The polygon is written only when it is new or different.
      def save(row, geometry, checksum)
        area_changed = row.new_record? || row.area_checksum != checksum
        row.area_checksum = checksum
        row.save!
        row.write_area!(geometry) if area_changed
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

      def close(row)
        row.update!(ended_at: @now)
        @events << ['ended', row]
      end

      # After the transaction, so a subscriber never sees a change that was rolled back.
      def publish
        @events.each do |name, row|
          ActiveSupport::Notifications.instrument("#{name}.#{EVENT_SUFFIX}", alert_id: row.id, source_id: @source.id)
        end
      end
    end
  end
end
