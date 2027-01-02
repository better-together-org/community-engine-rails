# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Sends a packet from the browser straight to the platform's S3 storage in signed parts, so it passes through
    # neither the web server nor the app. An unfinished upload is resumed by choosing the same file again.
    module DirectUpload
      PART_SIZE = 16.megabytes
      URL_TTL = 1.hour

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
        return I18n.t('better_together.new_platform_setup_steps.upload_errors.wrong_type') unless filename.to_s.match?(PacketStore::EXTENSIONS)
        return I18n.t('better_together.new_platform_setup_steps.upload_errors.empty') unless byte_size.positive?

        I18n.t('better_together.new_platform_setup_steps.upload_errors.too_large') if byte_size > BlobPolicy.max_archive_bytes
      end

      # The platform's one open upload, if it is for this same file and storage still has it.
      def resumable(platform, filename:, byte_size:, modified:)
        import = SeedImport.open_upload_for(platform)
        return unless import && same_file?(import, filename, byte_size, modified)
        return unless import.service_name == service_name_for(platform)

        import unless lost?(import)
      end

      def same_file?(import, filename, byte_size, modified)
        import.filename == filename && import.byte_size == byte_size && import.storage_key.end_with?("-m#{modified}")
      end

      # Storage may drop an unfinished upload on its own, for example by a bucket lifecycle rule.
      def lost?(import)
        stored_parts(import)
        false
      rescue Aws::S3::Errors::NoSuchUpload
        true
      end

      # Opens an upload in place of any other unfinished one for the platform.
      def start!(platform, filename:, byte_size:, modified:)
        others = SeedImport.for_platform(platform).uploading.to_a
        import = SeedImport.create!(platform:, filename:, byte_size:, status: 'uploading',
                                    service_name: service_name_for(platform),
                                    storage_key: "seed-import-#{SecureRandom.uuid}-m#{modified}")
        open_multipart!(import)
        others.each(&:cancel!)
        import
      end

      def open_multipart!(import)
        upload = object(import).initiate_multipart_upload(**PacketStore.private_options(service(import)))
        import.update!(upload_id: upload.id)
      rescue StandardError
        upload&.abort
        import.delete # nothing is left in storage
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

      def object(import)
        service(import).bucket.object(import.storage_key)
      end

      def service(import)
        PacketStore.service(import)
      end
    end
  end
end
