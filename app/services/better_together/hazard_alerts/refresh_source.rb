# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Makes the stored alerts match what one source reports now. A failed or
    # incomplete fetch records the error and changes nothing, so an alert is never
    # removed because we could not reach the service.
    class RefreshSource
      EVENT_SUFFIX = 'hazard_alerts.better_together'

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

        stored = store(result.alerts)
        publish
        stored
      rescue StandardError => e
        fail_with("#{e.class}: #{e.message}")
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
          # A refresh that started later has already stored newer data than ours.
          next if @source.last_success_at && @source.last_success_at > @now

          apply(alerts)
        end
      end

      # One unusable alert must not hold back the rest. When any fails, nothing is closed for
      # being unlisted and the refresh counts as failed.
      def apply(alerts)
        open_rows = @source.alerts.open.index_by(&:external_key)
        writer = AlertWriter.new(@source, now: @now, events: @events)
        failures = alerts.index_by(&:external_key).filter_map { |key, data| writer.call(open_rows.delete(key), data) }
        return finish(open_rows.values) if failures.empty?

        fail_with("#{failures.size} alert(s) could not be stored: #{failures.first}")
      end

      # What is left was reported ended or is no longer listed.
      def finish(unlisted)
        writer = AlertWriter.new(@source, now: @now, events: @events)
        unlisted.each { |row| writer.close(row) }
        @source.record_success!(now: @now)
        :stored
      end

      # After the transaction, so a subscriber never sees a change that was rolled back.
      def publish
        @events.each { |name, row| announce(name, row) }
      end

      # A failing subscriber must not lose the other events or mark stored data as failed.
      def announce(name, row)
        ActiveSupport::Notifications.instrument("#{name}.#{EVENT_SUFFIX}", alert_id: row.id, source_id: @source.id)
      rescue StandardError => e
        Rails.logger.error("[HazardAlerts] subscriber failed #{name} alert=#{row.id} #{e.class}: #{e.message}")
      end
    end
  end
end
