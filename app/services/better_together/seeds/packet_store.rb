# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Keeps a seed packet archive in the target platform's storage service (the default service when it has none).
    # No blob or attachment is made: the key is only reachable through its SeedImport.
    module PacketStore
      EXTENSIONS = /\.(tar\.gz|tgz)\z/i

      module_function

      def rejection_for(uploaded)
        name = uploaded.respond_to?(:original_filename) ? uploaded.original_filename.to_s : ''
        return 'choose a .tar.gz seed packet' unless name.match?(EXTENSIONS)

        'the packet is larger than this server accepts' if uploaded.size > BlobPolicy.max_archive_bytes
      end

      def store!(platform, uploaded)
        service_name = DirectUpload.service_name_for(platform)
        import = SeedImport.create!(platform:, filename: uploaded.original_filename, byte_size: uploaded.size,
                                    service_name:, storage_key: "seed-import-#{SecureRandom.uuid}")
        File.open(uploaded.tempfile.path, 'rb') { |io| service(import).upload(import.storage_key, io) }
        import
      rescue StandardError
        import&.delete # the upload failed, so there is no archive to remove
        raise
      end

      # Streams the archive to a throwaway local file and yields its path.
      def with_local_copy(import)
        Dir.mktmpdir('seed-import-') do |dir|
          path = File.join(dir, 'packet.tar.gz')
          File.open(path, 'wb') { |file| service(import).download(import.storage_key) { |chunk| file.write(chunk) } }
          yield path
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
