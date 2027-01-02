# frozen_string_literal: true

# rubocop:disable Metrics/AbcSize, Metrics/MethodLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/ClassLength, Layout/LineLength

require 'digest'
require 'fileutils'

module BetterTogether
  module Seeds
    # Writes everything a platform owns as a protocol 2.0 packet directory: record files, content-addressed
    # blobs and a MANIFEST.json, so Seeds::Plant can rebuild the platform on another host. Only registered
    # seed types are written, only rows owned by the platform, and no credentials, tokens or secrets.
    # Rows that point at something outside the packet (for example a person on another platform) are left out.
    # With a viewer (the web export), member content is limited to what that user's policy scopes return.
    class PlatformExport
      Result = Data.define(:path, :counts, :warnings, :omitted) do
        # Warnings other than the left out counts, which screens word from +omitted+.
        def other_warnings
          warnings.grep_v(/ left out because /)
        end
      end

      # Types left out of a full export: the platform row itself is created by the target's wizard.
      SKIPPED_TYPES = %i[platform].freeze

      def self.call(...)
        new(...).call
      end

      def initialize(platform:, destination:, include_people: true, created_by: 'platform export', viewer: nil)
        @platform = platform
        @root = Pathname.new(destination.to_s).expand_path
        @include_people = include_people
        @created_by = created_by
        @viewer = viewer
        @warnings = []
        @counts = {}
        @omitted = {}
        @keys = {}
        @record_files = []
      end

      def call
        raise ArgumentError, 'destination must be an empty directory' if @root.exist? && @root.children.any?

        FileUtils.mkdir_p(@root.join('records'))
        FileUtils.mkdir_p(@root.join('blobs'))
        definitions = Registry.ordered.reject { |d| skip?(d) }
        rows = definitions.to_h { |definition| [definition, scope_for(definition).to_a] }
        rows.each do |definition, records|
          records.each { |record| @keys[record.id] = key_for(definition, record) }
          write_type(definition, records)
        end
        write_envelope
        write_manifest
        Result.new(@root.to_s, @counts, @warnings, @omitted)
      end

      private

      def skip?(definition)
        return true if SKIPPED_TYPES.include?(definition.name)

        !@include_people && %i[person person_platform_membership person_community_membership].include?(definition.name)
      end

      def scope_for(definition)
        rows = owned_rows(definition)
        return rows unless @viewer && definition.viewer_scoped

        return definition.viewer_scoped.call(rows, @viewer, @platform) if definition.viewer_scoped.respond_to?(:call)

        visible = Pundit.policy_scope!(@viewer, definition.model)
        rows.where(id: visible.reorder(nil).reselect(definition.model.arel_table[:id]))
      end

      def owned_rows(definition)
        return definition.hook(:export_scope).call(@platform) if definition.hook(:export_scope)

        model = definition.model
        return model.none unless definition.platform_column && model.column_names.include?(definition.platform_column.to_s)

        model.where(definition.platform_column => @platform.id)
      end

      def key_for(definition, record)
        value = definition.natural_key_columns.first && !definition.natural_key_via_attribute && definition.by_refs.empty? ? record.public_send(definition.natural_key_columns.first) : nil
        return value.to_s if value.present? && value.to_s.match?(%r{\A[A-Za-z0-9][A-Za-z0-9._:/@+-]{0,254}\z})

        "#{definition.name.to_s.tr('_', '-')}-#{Digest::SHA256.hexdigest(record.id.to_s)[0, 16]}"
      end

      def write_type(definition, records)
        # A record left out loses its key, so nothing written after it can point at it.
        kept = complete_records(definition, records)
        entries = kept.filter_map { |record| entry_for(definition, record) }
        omitted = records.size - entries.size
        record_omission(definition, omitted) if omitted.positive?
        return if entries.empty?

        @counts[definition.name] = entries.size
        file = "records/#{definition.name}.yml"
        File.write(@root.join(file), { 'version' => '2.0', 'type' => definition.name.to_s, 'records' => entries }.to_yaml)
        @record_files << file
      end

      # Drops records that need something outside the packet, repeating until none that is left points at
      # one dropped here (a navigation item's parent, for example).
      def complete_records(definition, records)
        loop do
          dropped = records.select { |record| refs_for(definition, record) == :incomplete }
          return records if dropped.empty?

          dropped.each { |record| @keys.delete(record.id) }
          records -= dropped
        end
      end

      def entry_for(definition, record)
        refs = refs_for(definition, record)
        return nil if refs == :incomplete

        entry = { 'key' => @keys.fetch(record.id) }
        entry['attributes'] = attributes_for(definition, record)
        entry['attributes']['type'] = record.class.name if definition.sti_column
        translations = translations_for(definition, record)
        entry['translations'] = translations if translations.any?
        warn_embeds(definition, entry['key'], translations)
        entry['refs'] = refs if refs.any?
        position = definition.position_column && record.public_send(definition.position_column)
        entry['position'] = position.to_i if position
        files = files_for(definition, record)
        entry['files'] = files if files.any?
        entry.delete('attributes') if entry['attributes'].empty?
        entry
      end

      # The record's own subclass for an STI type, so its subclass fields are exported; nil for plain types.
      def subtype(definition, record)
        definition.sti_column ? record.class.name : nil
      end

      def attributes_for(definition, record)
        type = subtype(definition, record)
        definition.writable_attributes_for(type).each_with_object({}) do |name, out|
          next if definition.translated_attributes_for(type).include?(name) || !record.respond_to?(name)

          value = Snapshot.normalise(record.public_send(name))
          out[name.to_s] = value unless value.nil?
        end
      end

      def translations_for(definition, record)
        definition.translated_attributes_for(subtype(definition, record)).each_with_object({}) do |field, out|
          next unless record.respond_to?("#{field}_backend")

          backend = record.public_send("#{field}_backend")
          I18n.available_locales.each do |locale|
            value = backend.read(locale, fallback: false)
            value = value.body&.to_html if value.respond_to?(:body)
            next if value.blank?

            (out[locale.to_s] ||= {})[field.to_s] = value.to_s
          end
        end
      end

      def refs_for(definition, record)
        definition.references_for(subtype(definition, record)).each_with_object({}) do |(slot, ref), out|
          if ref.many
            keys = Array(record.public_send(slot)).filter_map { |item| @keys[item.id] }
            out[slot.to_s] = keys.map { |key| { 'type' => ref.types.first.to_s, 'key' => key } } if keys.any?
            next
          end
          target = record.public_send(slot)
          next if target.nil? && ref.optional
          return :incomplete if target.nil?

          type = ref.types.find { |t| target.is_a?(Registry.fetch(t).model) }
          if type == :platform
            out[slot.to_s] = { 'type' => 'platform', 'key' => 'self' } if target.id == @platform.id
            return :incomplete unless target.id == @platform.id

            next
          end
          key = type && @keys[target.id]
          # With a viewer, a record in a community they cannot see is left out, never moved to another one.
          return :incomplete if key.nil? && @viewer && type == :community

          next if key.nil? && ref.optional
          return :incomplete unless key

          out[slot.to_s] = { 'type' => type.to_s, 'key' => key }
        end
      end

      def record_omission(definition, omitted)
        @omitted[definition.name] = omitted
        @warnings << "#{definition.name}: #{omitted} left out because something they belong to is not in the packet"
      end

      def warn_embeds(definition, key, translations)
        return unless translations.values.any? { |fields| fields.values.any? { |v| v.include?('<action-text-attachment') } }

        @warnings << "#{definition.name} #{key}: images or blocks embedded in the text are not carried"
      end

      def files_for(definition, record)
        definition.attachments_for(subtype(definition, record)).keys.flat_map do |name|
          attachment = record.public_send(name)
          next [] unless attachment.attached?

          Array(attachment.respond_to?(:attachments) ? attachment.attachments : attachment.attachment).filter_map { |a| file_entry(name, a.blob) }
        end
      end

      def file_entry(attachment_name, blob)
        if blob.byte_size > BlobPolicy.max_blob_bytes
          @warnings << "#{blob.filename}: #{blob.byte_size} bytes is over the blob limit; not exported"
          return nil
        end
        sha = copy_blob(blob)
        { 'attachment' => attachment_name.to_s, 'blob' => "blobs/#{sha}", 'filename' => blob.filename.to_s,
          'content_type' => blob.content_type.presence || 'application/octet-stream', 'checksum' => sha }
      rescue StandardError => e
        @warnings << "#{blob.filename}: #{e.class}: #{e.message}"
        nil
      end

      # Streams the blob into a temp file while hashing, then names the file by its sha256.
      def copy_blob(blob)
        digest = Digest::SHA256.new
        temp = @root.join('blobs', ".tmp-#{SecureRandom.hex(6)}")
        File.open(temp, 'wb') do |out|
          blob.download do |chunk|
            digest.update(chunk)
            out.write(chunk)
          end
        end
        sha = digest.hexdigest
        target = @root.join('blobs', sha)
        target.exist? ? FileUtils.rm_f(temp) : FileUtils.mv(temp, target)
        @media_types ||= {}
        @media_types[sha] = blob.content_type.presence || 'application/octet-stream'
        sha
      end

      def write_envelope
        id = "export-#{@platform.identifier}-#{Time.current.utc.strftime('%Y%m%d%H%M%S')}"
        envelope = {
          'better_together' => {
            'version' => '2.0',
            'seed' => { 'type' => 'BetterTogether::Seed', 'identifier' => id, 'created_by' => @created_by,
                        'created_at' => Time.current.utc.iso8601,
                        'description' => "#{@viewer ? 'Export' : 'Full export'} of #{@platform.identifier}", 'origin' => { 'platforms' => [@platform.identifier] } },
            'seed_pack' => { 'schema_version' => '1.0', 'pack_type' => 'platform_export', 'install_tier' => 'optional',
                             'selectable_in_setup_wizard' => false, 'dependencies' => [] },
            'packet' => { 'id' => id, 'version' => '1.0.0', 'mode' => 'add_only', 'default_locale' => I18n.default_locale.to_s,
                          'locales' => I18n.available_locales.map(&:to_s), 'unsupported_locale_policy' => 'skip',
                          'records' => @record_files }
          }
        }
        File.write(@root.join('packet.yml'), envelope.to_yaml)
      end

      def write_manifest
        files = @root.glob('**/*').select(&:file?).map { |f| f.relative_path_from(@root).to_s }.reject { |f| f.start_with?('MANIFEST.json') }.sort.map do |relative|
          path = @root.join(relative)
          sha = Manifest.sha256_of(path)
          media = relative.start_with?('blobs/') ? @media_types.fetch(sha, 'application/octet-stream') : 'application/yaml'
          { 'path' => relative, 'sha256' => sha, 'size' => path.size, 'media_type' => media }
        end
        document = { 'schema' => '2.0', 'algorithm' => 'sha256', 'generated_at' => Time.current.utc.iso8601, 'files' => files }
        File.write(@root.join('MANIFEST.json'), JSON.pretty_generate(document))
      end
    end
  end
end
# rubocop:enable Metrics/AbcSize, Metrics/MethodLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/ClassLength, Layout/LineLength
