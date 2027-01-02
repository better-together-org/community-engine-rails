# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Keeps a seed packet archive in the target platform's storage service (the default service when it has none).
    # No blob or attachment is made: the key is only reachable through its SeedImport.
    module PacketStore
      EXTENSIONS = /\.(tar\.gz|tgz)\z/i
      OVERSIZE = 'the stored packet is larger than the one uploaded'

      module_function

      def rejection_for(uploaded)
        name = uploaded.respond_to?(:original_filename) ? uploaded.original_filename.to_s : ''
        return I18n.t('better_together.new_platform_setup_steps.upload_errors.wrong_type') unless name.match?(EXTENSIONS)

        I18n.t('better_together.new_platform_setup_steps.upload_errors.too_large') if uploaded.size > BlobPolicy.max_archive_bytes
      end

      def store!(platform, uploaded)
        service_name = DirectUpload.service_name_for(platform)
        import = SeedImport.create!(platform:, filename: uploaded.original_filename, byte_size: uploaded.size,
                                    service_name:, storage_key: "seed-import-#{SecureRandom.uuid}")
        upload(import, uploaded.tempfile.path)
        import
      rescue StandardError
        import&.delete # the upload failed, so there is no archive to remove
        raise
      end

      def upload(import, path)
        storage = service(import)
        return File.open(path, 'rb') { |io| storage.upload(import.storage_key, io) } unless storage.respond_to?(:bucket)

        storage.bucket.object(import.storage_key).upload_file(path, **private_options(storage))
      end

      # A public media service marks each upload world-readable; a packet must never be.
      def private_options(storage)
        storage.upload_options.except(:acl)
      end

      # Streams the archive to a throwaway local file and yields its path.
      def with_local_copy(import)
        Dir.mktmpdir('seed-import-') do |dir|
          path = File.join(dir, 'packet.tar.gz')
          download(import, path)
          yield path
        end
      end

      # The stored object can be replaced after upload, so the download stops at the size that was accepted.
      def download(import, path)
        limit = [import.byte_size, BlobPolicy.max_archive_bytes].compact.min
        received = 0
        File.open(path, 'wb') do |file|
          service(import).download(import.storage_key) do |chunk|
            received += chunk.bytesize
            raise PacketArchive::Rejected, OVERSIZE if received > limit

            file.write(chunk)
          end
        end
      end

      def delete(import)
        DirectUpload.abort!(import) if import.upload_id.present?
        service(import).delete(import.storage_key)
      end

      def service(import)
        ActiveStorage::Blob.services.fetch(import.service_name)
      end
    end
  end
end
