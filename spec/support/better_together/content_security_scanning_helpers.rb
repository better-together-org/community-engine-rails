# frozen_string_literal: true

# Turns file scanning on for an example and records attached files in a given scan state.
module ContentSecurityScanningHelpers
  def with_content_security_scanning
    original = BetterTogether.content_security
    scanning = ActiveSupport::OrderedOptions.new.merge!(enabled: true, engine: 'clamav', fail_mode: 'hold_until_clean',
                                                        enabled_surfaces: %w[uploads attachments])
    BetterTogether.content_security = ActiveSupport::OrderedOptions.new.merge!(malware_scanning: scanning)
    yield
  ensure
    BetterTogether.content_security = original
  end

  # An attached file and its scan record. Nothing is queued for scanning.
  def scanned_file(platform, name, state)
    record = create(:better_together_upload, platform:)
    record.file.attach(io: StringIO.new(name), filename: name, content_type: 'text/plain')
    item = BetterTogether::ContentSecurity::Item.find_or_initialize_by(attachable: record, attachment_name: 'file',
                                                                       blob_id: record.file.blob.id)
    item.update!(platform:, source_surface: 'uploads', lifecycle_state: state, aggregate_verdict: state)
    record.file.blob
  end
end
