# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Writes a full export of one platform as a .tar.gz in a private directory under tmp/ and records the
    # outcome on the platform so its page can offer the download. Only the newest export is kept.
    class ExportJob < ApplicationJob
      queue_as :default

      def self.state(platform)
        (platform.settings || {})['seed_export']&.deep_symbolize_keys
      end

      def self.directory(platform)
        Rails.root.join('tmp', 'seed_exports', platform.id.to_s)
      end

      def perform(platform_id)
        @platform = Platform.find(platform_id)
        record('running')
        result = build
        record('completed', file: result[:file], counts: result[:counts], warnings: result[:warnings].first(20))
      rescue StandardError => e
        record('failed', error: e.message) if @platform
        raise
      end

      private

      def build
        root = self.class.directory(@platform)
        FileUtils.rm_rf(root)
        FileUtils.mkdir_p(root, mode: 0o700)
        packet = root.join('packet')
        result = PlatformExport.call(platform: @platform, destination: packet, created_by: 'platform export (host UI)')
        file = "#{@platform.identifier}-#{Time.current.utc.strftime('%Y%m%d%H%M%S')}.tar.gz"
        PacketArchive.create(packet, root.join(file))
        FileUtils.rm_rf(packet)
        { file:, counts: result.counts, warnings: result.warnings }
      end

      def record(status, extra = {})
        value = { 'status' => status, 'at' => Time.current.utc.iso8601 }.merge(extra.deep_stringify_keys)
        @platform.update_column(:settings, (@platform.settings || {}).merge('seed_export' => value)) # rubocop:disable Rails/SkipsModelValidations
      end
    end
  end
end
