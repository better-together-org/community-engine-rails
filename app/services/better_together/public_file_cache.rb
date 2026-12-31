# frozen_string_literal: true

module BetterTogether
  # Keeps pieces of public files from remote storage (S3, Garage) on the app server's disk, so that many visitors
  # reading one file cost one download from storage. Callers must authorize the request and only pass files that
  # are public: nothing here checks who is asking.
  class PublicFileCache
    SEGMENT_BYTES = 1.megabyte
    DEFAULT_LIMIT_MB = 2048
    # After this share of the limit has been written, the cache is measured and trimmed again.
    PRUNE_AFTER_SHARE = 0.05
    PRUNE_TO_SHARE = 0.9

    class << self
      def default
        @default ||= new(
          dir: ENV['BTS_PUBLIC_FILE_CACHE_DIR'].presence || Rails.root.join('tmp/public_file_cache'),
          limit: ENV.fetch('BTS_PUBLIC_FILE_CACHE_MB', DEFAULT_LIMIT_MB).to_i.megabytes
        )
      end
    end

    attr_reader :dir, :limit

    def initialize(dir:, limit:)
      @dir = Pathname(dir)
      @limit = limit
      @written = nil
      @lock = Mutex.new
    end

    # Files already on local disk gain nothing from a second copy.
    def cacheable?(blob)
      limit.positive? && blob.byte_size.positive? && remote?(blob.service)
    end

    # Yields the bytes of +range+ a piece at a time, from disk where held and from storage otherwise.
    def each(blob, range)
      (range.begin / SEGMENT_BYTES).upto(range.end / SEGMENT_BYTES) do |index|
        yield wanted_part(segment(blob, index), index * SEGMENT_BYTES, range)
      end
    end

    def delete(key)
      FileUtils.rm_rf(blob_dir(key))
    end

    # Removes the least recently read pieces until the cache is back under its limit.
    def prune
      files = Dir.glob(dir.join('**', '*')).filter_map { |path| stat(path) }
      total = files.sum { |_path, size, _used| size }
      return if total <= limit

      files.sort_by { |_path, _size, used| used }.each do |path, size, _used|
        break if total <= limit * PRUNE_TO_SHARE

        FileUtils.rm_f(path)
        total -= size
      end
    end

    private

    # The part of a piece starting at +offset+ that falls inside +range+.
    def wanted_part(data, offset, range)
      data.byteslice([range.begin - offset, 0].max..[range.end - offset, data.bytesize - 1].min)
    end

    def remote?(service)
      service.class.name != 'ActiveStorage::Service::DiskService'
    end

    def blob_dir(key)
      dir.join(key[0, 2], key)
    end

    def stat(path)
      info = File.stat(path)
      [path, info.size, info.mtime] if info.file?
    rescue Errno::ENOENT
      nil
    end

    def segment(blob, index)
      offset = index * SEGMENT_BYTES
      size = [SEGMENT_BYTES, blob.byte_size - offset].min
      path = blob_dir(blob.key).join(index.to_s)

      read(path, size) || fetch(blob, offset, size, path)
    end

    def read(path, size)
      return unless File.size?(path) == size

      FileUtils.touch(path)
      File.binread(path)
    rescue SystemCallError
      nil
    end

    def fetch(blob, offset, size, path)
      data = blob.service.download_chunk(blob.key, offset...(offset + size))
      store(path, data) if data.bytesize == size
      data
    end

    # A full or read-only disk must not stop the file being served. The rename keeps half-written pieces unseen.
    def store(path, data)
      FileUtils.mkdir_p(path.dirname)
      partial = "#{path}.#{Process.pid}.#{Thread.current.object_id}.part"
      File.binwrite(partial, data)
      File.rename(partial, path)
      prune if prune_due?(data.bytesize)
    rescue SystemCallError => e
      Rails.logger.warn("[BetterTogether::PublicFileCache] not cached: #{e.class}")
    end

    # Due on the first write of a process, then after each further share of the limit.
    def prune_due?(bytes)
      @lock.synchronize do
        due = @written.nil? || (@written += bytes) >= limit * PRUNE_AFTER_SHARE
        @written = 0 if due
        due
      end
    end
  end
end
