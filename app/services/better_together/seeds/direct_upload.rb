# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Sends a packet from the browser straight to the platform's S3 storage in signed parts, so it passes through
    # neither the web server nor the app. An unfinished upload is resumed by choosing the same file again.
    module DirectUpload
      PART_SIZE = 16.megabytes
      URL_TTL = 1.hour
      CORS_MAX_AGE = 3600

      module_function

      def service_name_for(platform)
        Storage::TenantService.service_name_for(platform) || ActiveStorage::Blob.service.name.to_s
      end

      def available_for?(platform)
        ActiveStorage::Blob.services.fetch(service_name_for(platform)).respond_to?(:bucket)
      end

      # Where the browser sends the parts, for the page's content security policy.
      def origin_for(platform)
        uri = URI.parse(ActiveStorage::Blob.services.fetch(service_name_for(platform)).bucket.url)
        "#{uri.scheme}://#{uri.host}#{":#{uri.port}" unless uri.port == uri.default_port}"
      end

      def rejection_for(filename, byte_size)
        return 'choose a .tar.gz seed packet' unless filename.to_s.match?(PacketStore::EXTENSIONS)
        return 'the packet is empty' unless byte_size.positive?

        'the packet is larger than this server accepts' if byte_size > BlobPolicy.max_archive_bytes
      end

      def resumable(platform, filename, byte_size)
        SeedImport.for_platform(platform).uploading.latest_first
                  .find_by(filename:, byte_size:, service_name: service_name_for(platform))
      end

      def start!(platform, filename:, byte_size:)
        import = SeedImport.create!(platform:, filename:, byte_size:, status: 'uploading',
                                    service_name: service_name_for(platform),
                                    storage_key: "seed-import-#{SecureRandom.uuid}")
        import.update!(upload_id: object(import).initiate_multipart_upload.id)
        import
      rescue StandardError
        import&.delete # nothing was opened in storage
        raise
      end

      def part_count(import)
        import.byte_size.fdiv(PART_SIZE).ceil
      end

      # Parts storage already holds in full, by number.
      def stored_parts(import)
        parts = object(import).multipart_upload(import.upload_id).parts({}).to_a
        full = parts.select { |part| part.size == part_size(import, part.part_number) }
        full.to_h { |part| [part.part_number, part.etag] }
      end

      def part_size(import, number)
        return 0 unless number.between?(1, part_count(import))

        number == part_count(import) ? import.byte_size - (PART_SIZE * (number - 1)) : PART_SIZE
      end

      def part_url(import, number)
        bucket = service(import).bucket
        Aws::S3::Presigner.new(client: bucket.client).presigned_url(
          :upload_part, bucket: bucket.name, key: import.storage_key, upload_id: import.upload_id,
                        part_number: number, expires_in: URL_TTL.to_i
        )
      end

      # Joins the parts when every one is there at its expected size; returns false otherwise.
      def complete!(import) # rubocop:disable Naming/PredicateMethod
        parts = stored_parts(import)
        return false unless parts.size == part_count(import)

        object(import).multipart_upload(import.upload_id).complete(
          multipart_upload: { parts: parts.sort.map { |number, etag| { part_number: number, etag: } } }
        )
        import.update!(status: 'staged', upload_id: nil)
        true
      end

      def abort!(import)
        object(import).multipart_upload(import.upload_id).abort
      rescue Aws::S3::Errors::NoSuchUpload
        nil
      end

      # Lets the browser at this address send parts to the bucket, keeping the bucket's other rules. A key that may
      # not manage them leaves the bucket as it is: the upload then works only if its owner has allowed it.
      def allow_origin!(platform, origin)
        bucket = ActiveStorage::Blob.services.fetch(service_name_for(platform)).bucket
        add_cors_rule(bucket, origin)
      rescue Aws::S3::Errors::ServiceError => e
        Rails.logger.warn("Seed upload: CORS not set on #{bucket&.name}: #{e.class}")
      end

      def add_cors_rule(bucket, origin)
        rules = cors_rules(bucket)
        return if rules.any? { |rule| rule[:allowed_origins].include?(origin) && rule[:allowed_methods].include?('PUT') }

        rule = { allowed_origins: [origin], allowed_methods: ['PUT'], allowed_headers: ['*'],
                 max_age_seconds: CORS_MAX_AGE }
        bucket.client.put_bucket_cors(bucket: bucket.name, cors_configuration: { cors_rules: rules + [rule] })
      end

      def cors_rules(bucket)
        # Some stores answer an empty response, not an error, for a bucket with no rules.
        bucket.client.get_bucket_cors(bucket: bucket.name).cors_rules.to_a.map(&:to_h)
      rescue Aws::S3::Errors::NoSuchCORSConfiguration
        []
      end

      def object(import)
        service(import).bucket.object(import.storage_key)
      end

      def service(import)
        PacketStore.service(import)
      end
    end
  end
end
