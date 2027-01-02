# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Writes an export of one platform as a .tar.gz in a private directory under tmp/ and records the
    # outcome on the platform so its page can offer the download. Only the newest export is kept.
    # The export holds what the requesting user may view; the operator's full export is a command-line task.
    class ExportJob < ApplicationJob
      queue_as :default

      def self.state(platform)
        (platform.settings || {})['seed_export']&.deep_symbolize_keys
      end

      # An export holds what its requester may view, so only they are offered it.
      def self.downloadable_by?(state, user)
        state.present? && state[:status] == 'completed' && state[:viewer_id].present? && state[:viewer_id] == user&.id
      end

      def self.directory(platform)
        Rails.root.join('tmp', 'seed_exports', platform.id.to_s)
      end

      # A job queued without a viewer (before this argument existed) is recorded as failed.
      def perform(platform_id, viewer_id = nil)
        @platform = Platform.find(platform_id)
        @viewer_id = viewer_id
        record('running')
        result = as_viewer(viewer_id) { build }
        record('completed', file: result[:file], counts: result[:counts], warnings: result[:warnings].first(20), omitted: result[:omitted])
      rescue StandardError => e
        record('failed', error: e.message) if @platform
        raise
      end

      private

      # Policy scopes read the current platform, and the request is checked again in case access ended.
      def as_viewer(viewer_id)
        @viewer = BetterTogether.user_class.find(viewer_id)
        Current.set(platform: @platform) do
          raise Pundit::NotAuthorizedError, 'export not allowed' unless PlatformPolicy.new(@viewer, @platform).export_seed?

          yield
        end
      end

      def build
        root = self.class.directory(@platform)
        FileUtils.rm_rf(root)
        FileUtils.mkdir_p(root, mode: 0o700)
        packet = root.join('packet')
        result = PlatformExport.call(platform: @platform, destination: packet, created_by: 'platform export (host UI)', viewer: @viewer)
        file = "#{@platform.identifier}-#{Time.current.utc.strftime('%Y%m%d%H%M%S')}.tar.gz"
        PacketArchive.create(packet, root.join(file))
        FileUtils.rm_rf(packet)
        { file:, counts: result.counts, warnings: result.other_warnings, omitted: result.omitted }
      end

      def record(status, extra = {})
        value = { 'status' => status, 'at' => Time.current.utc.iso8601, 'viewer_id' => @viewer_id }
        value.merge!(extra.deep_stringify_keys)
        @platform.update_column(:settings, (@platform.settings || {}).merge('seed_export' => value)) # rubocop:disable Rails/SkipsModelValidations
      end
    end
  end
end
