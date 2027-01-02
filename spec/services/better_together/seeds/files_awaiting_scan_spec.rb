# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Seeds::FilesAwaitingScan do
  include ContentSecurityScanningHelpers

  let(:platform) { create(:better_together_platform) }

  def waiting = described_class.call(platform)

  it "names each held file of this platform once, and no other platform's", :aggregate_failures do
    pending = scanned_file(platform, 'waiting.pdf', 'pending_scan')
    held = scanned_file(platform, 'held.pdf', 'review_required')
    blocked = scanned_file(platform, 'blocked.pdf', 'blocked')
    scanned_file(platform, 'clean.pdf', 'clean')
    scanned_file(create(:better_together_platform), 'elsewhere.pdf', 'pending_scan')

    expect(waiting).to eq(pending.id => :pending, held.id => :held, blocked.id => :blocked)
  end

  it 'leaves out a file that was removed, and a shared one already clean elsewhere', :aggregate_failures do
    removed = scanned_file(platform, 'removed.pdf', 'pending_scan')
    ActiveStorage::Attachment.where(blob_id: removed.id).delete_all
    shared = scanned_file(platform, 'shared.pdf', 'clean')
    other = create(:better_together_upload, platform:)
    other.file.attach(shared)
    BetterTogether::ContentSecurity::Item.create!(platform:, blob: shared, attachable: other, attachment_name: 'file',
                                                  source_surface: 'uploads', lifecycle_state: 'pending_scan',
                                                  aggregate_verdict: 'pending_scan')

    expect(waiting).to be_empty
  end

  it 'counts an embedded file whose review record is still held, although its scan was clean' do
    blob = scanned_file(platform, 'inline.png', 'clean')
    BetterTogether::ContentSecurity::Subject.create!(
      platform:, subject: platform, active_storage_blob: blob, attachment_name: "body:embed:#{blob.id}",
      source_surface: 'ce_action_text:platform:body', lifecycle_state: 'pending_scan', aggregate_verdict: 'review_required'
    )

    expect(waiting).to eq(blob.id => :held)
  end
end
