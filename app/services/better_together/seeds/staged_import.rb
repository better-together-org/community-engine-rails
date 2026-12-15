# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Holds one uploaded packet archive for a platform between "upload", "preview" and "import" in the
    # new-platform wizard. The archive sits in a private per-platform directory under tmp/ and is only ever
    # read by Seeds::Plant, which re-checks size, layout, manifest and signature when it unpacks it.
    class StagedImport
      class Rejected < StandardError; end

      EXTENSIONS = /\.(tar\.gz|tgz)\z/i

      def initialize(platform)
        @platform = platform
      end

      def dir
        Rails.root.join('tmp', 'seed_imports', @platform.id.to_s)
      end

      def archive_path
        dir.join('packet.tar.gz')
      end

      def plan_path
        dir.join('plan.json')
      end

      def staged?
        archive_path.file?
      end

      # The most recent dry-run report, or nil when nothing is staged.
      def plan
        return nil unless plan_path.file?

        JSON.parse(plan_path.read).deep_symbolize_keys
      end

      def stage!(uploaded)
        name = uploaded.respond_to?(:original_filename) ? uploaded.original_filename.to_s : ''
        raise Rejected, 'choose a .tar.gz seed packet' unless name.match?(EXTENSIONS)
        raise Rejected, 'the packet is larger than this server accepts' if uploaded.size > BlobPolicy.max_archive_bytes

        discard!
        FileUtils.mkdir_p(dir, mode: 0o700)
        FileUtils.cp(uploaded.tempfile.path, archive_path)
      end

      # Dry run: unpacks, verifies and plans against the platform, writing nothing to it.
      def plan!
        report = Plant.call(path: archive_path, platform: @platform, apply: false)
        plan_path.write(JSON.generate(report))
        report.deep_symbolize_keys
      rescue PacketArchive::Rejected, ArgumentError, KeyError, Psych::Exception => e
        discard!
        raise Rejected, e.message
      end

      def discard!
        FileUtils.rm_rf(dir)
      end
    end
  end
end
