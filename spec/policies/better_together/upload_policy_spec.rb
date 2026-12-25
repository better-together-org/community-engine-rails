# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::UploadPolicy do
  let(:creator_user) { create(:better_together_user, :confirmed) }
  let(:other_user) { create(:better_together_user, :confirmed) }
  let(:upload) { create(:better_together_upload, creator: creator_user.person, privacy: 'private') }

  around do |example|
    original = BetterTogether.content_security

    config = ActiveSupport::OrderedOptions.new
    malware_scanning = ActiveSupport::OrderedOptions.new
    malware_scanning.enabled = true
    malware_scanning.engine = 'clamav'
    malware_scanning.host = '127.0.0.1'
    malware_scanning.port = 3310
    malware_scanning.timeout = 1
    malware_scanning.max_stream_bytes = 5.megabytes
    malware_scanning.fail_mode = 'hold_until_clean'
    malware_scanning.enabled_surfaces = ['uploads']
    config.malware_scanning = malware_scanning

    BetterTogether.content_security = config
    example.run
  ensure
    BetterTogether.content_security = original
  end

  before do
    upload.file.attach(io: StringIO.new('download body'), filename: 'download.txt', content_type: 'text/plain')
    upload.save!
  end

  describe '#download?' do
    it 'allows the creator to hit the download action while the content gate is still pending' do
      expect(described_class.new(creator_user, upload).download?).to be(true)
    end

    it 'allows the creator after an explicit private release' do
      upload.content_security_item.update!(
        lifecycle_state: 'clean',
        aggregate_verdict: 'clean',
        released_at: Time.current
      )

      expect(described_class.new(creator_user, upload).download?).to be(true)
    end

    it 'allows public downloads only after explicit public release' do
      public_upload = create(:better_together_upload, creator: creator_user.person, privacy: 'public')
      public_upload.file.attach(io: StringIO.new('public body'), filename: 'public.txt', content_type: 'text/plain')
      public_upload.save!

      expect(described_class.new(other_user, public_upload).download?).to be(true)

      public_upload.content_security_item.update!(
        lifecycle_state: 'clean',
        aggregate_verdict: 'clean',
        released_at: Time.current
      )

      expect(described_class.new(other_user, public_upload).download?).to be(true)
    end
  end

  describe 'a private file with no recorded uploader' do
    let(:orphan) do
      build(:better_together_upload, creator: nil, privacy: 'private').tap do |file|
        file.file.attach(io: StringIO.new('orphan'), filename: 'orphan.txt', content_type: 'text/plain')
        file.save!
      end
    end

    it 'is closed to signed-out visitors and to any signed-in person' do
      [nil, other_user].each do |user|
        policy = described_class.new(user, orphan)

        expect([policy.show?, policy.update?, policy.download?, policy.inline?]).to all(be(false))
      end
    end

    it 'is not listed for a signed-out visitor' do
      orphan

      expect(described_class::Scope.new(nil, BetterTogether::Upload).resolve).to be_empty
    end
  end

  describe 'SelectableScope' do
    it 'offers a person without platform management only their own files' do
      theirs = create(:better_together_upload, creator: other_user.person, privacy: 'private')
      own = upload
      public_orphan = create(:better_together_upload, creator: nil, privacy: 'private')
      BetterTogether::Upload.where(id: public_orphan.id).update_all(privacy: 'public')

      resolved = described_class::SelectableScope.new(creator_user, BetterTogether::Upload).resolve

      expect(resolved).to include(own)
      expect(resolved).not_to include(theirs, public_orphan)
    end
  end
end
