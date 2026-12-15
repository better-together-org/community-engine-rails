# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Plants the packet a steward staged in the new-platform wizard, in the background, and records the
    # outcome on the platform so the wizard can show progress. The staged archive is removed afterwards.
    class PlantJob < ApplicationJob
      queue_as :default

      def self.state(platform)
        (platform.settings || {})['seed_import']&.deep_symbolize_keys
      end

      def perform(platform_id, planted_by_id = nil)
        @platform = Platform.find(platform_id)
        @staged = StagedImport.new(@platform)
        return unless @staged.staged?

        record('running')
        report = plant(planted_by_id)
        record(report[:errors].blank? ? 'completed' : 'failed', report)
      rescue PacketArchive::Rejected, ArgumentError => e
        record('failed', { errors: [{ record: 'packet', message: e.message }] })
      rescue StandardError => e
        record('failed', { errors: [{ record: 'packet', message: e.message }] })
        raise
      ensure
        @staged&.discard!
      end

      private

      def plant(planted_by_id)
        planter = planted_by_id && Person.find_by(id: planted_by_id)
        Plant.call(path: @staged.archive_path, platform: @platform, apply: true, planted_by: planter)
      end

      def record(status, report = nil)
        return unless @platform

        summary = report&.slice(:created, :updated, :unchanged, :skipped_edited, :records, :errors)
        value = { 'status' => status, 'report' => summary }.compact
        @platform.update_column(:settings, (@platform.settings || {}).merge('seed_import' => value)) # rubocop:disable Rails/SkipsModelValidations
      end
    end
  end
end
