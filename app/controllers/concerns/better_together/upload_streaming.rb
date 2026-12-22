# frozen_string_literal: true

module BetterTogether
  # Streams an upload from storage, whole or one byte range at a time, so a PDF reader can open a large file
  # without downloading all of it. The including controller authorizes the file before calling send_file_bytes.
  module UploadStreaming
    extend ActiveSupport::Concern

    # Bytes read from storage at a time when streaming part of a file.
    RANGE_CHUNK_BYTES = 5.megabytes

    private

    def send_file_bytes(blob, disposition)
      ranges = requested_ranges(blob)
      return refuse_range(blob) if ranges && ranges.empty?

      # Several ranges at once, or a header that cannot be read, get the whole file.
      range = ranges.first if ranges&.one?
      # A reader asks for a file in many pieces; count the download once, with the piece that starts it.
      track_download if range.nil? || range.begin.zero?
      stream_blob(blob, disposition, range)
    end

    # A range asked for on condition that the file is unchanged is ignored when it has changed.
    def requested_ranges(blob)
      return unless rangeable?(blob)

      condition = request.headers['If-Range']
      return if condition.present? && !response.headers.values_at('ETag', 'Last-Modified').include?(condition)

      Rack::Utils.get_byte_ranges(request.headers['Range'], blob.byte_size)
    end

    # Compressed types are sent whole: compressing one part would no longer match its byte positions.
    def rangeable?(blob)
      BetterTogether::Engine::DELIVERY_COMPRESSIBLE_TYPES.exclude?(blob.content_type)
    end

    # Browsers only reuse part of a file they already hold when its tag is strong. A compressed type keeps a weak
    # one, because the bytes sent are not the file's own.
    def tag_entity(blob)
      rangeable?(blob) ? response.strong_etag = blob.checksum : response.weak_etag = blob.checksum
    end

    def refuse_range(blob)
      response.headers['Content-Range'] = "bytes */#{blob.byte_size}"
      head :range_not_satisfiable
    end

    def stream_blob(blob, disposition, range)
      response.headers.merge!(
        'Content-Disposition' => content_disposition(blob, disposition), 'Content-Type' => blob.content_type,
        'Content-Length' => (range ? range.size : blob.byte_size).to_s, 'Accept-Ranges' => (rangeable?(blob) ? 'bytes' : 'none')
      )
      mark_partial(blob, range) if range
      self.response_body = blob_body(blob, range)
    end

    def mark_partial(blob, range)
      response.status = :partial_content
      response.headers['Content-Range'] = "bytes #{range.begin}-#{range.end}/#{blob.byte_size}"
    end

    def cache_on_server?(blob)
      public_file? && BetterTogether::PublicFileCache.default.cacheable?(blob)
    end

    def cached_body(blob, range)
      Enumerator.new do |yielder|
        BetterTogether::PublicFileCache.default.each(blob, range) { |bytes| yielder << bytes }
      end
    end

    def blob_body(blob, range)
      return cached_body(blob, range || (0..(blob.byte_size - 1))) if cache_on_server?(blob)
      return whole_body(blob) unless range

      ranged_body(blob, range)
    end

    def whole_body(blob)
      Enumerator.new { |yielder| blob.download { |chunk| yielder << chunk } }
    end

    def ranged_body(blob, range)
      Enumerator.new do |yielder|
        range.step(RANGE_CHUNK_BYTES) do |from|
          to = [from + RANGE_CHUNK_BYTES - 1, range.end].min
          yielder << blob.service.download_chunk(blob.key, from..to)
        end
      end
    end
  end
end
