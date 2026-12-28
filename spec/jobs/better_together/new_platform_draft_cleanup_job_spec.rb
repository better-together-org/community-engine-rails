# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::NewPlatformDraftCleanupJob do
  def draft(created_at: 30.days.ago, **attrs)
    suffix = SecureRandom.hex(6)
    platform = BetterTogether::HostedPlatform.create!(
      { name: "New Platform #{suffix}", host_url: "https://draft-#{suffix}.pending.invalid",
        privacy: 'private', time_zone: 'Etc/UTC' }.merge(attrs)
    )
    platform.update_columns(created_at:) # rubocop:disable Rails/SkipsModelValidations
    platform
  end

  it 'removes an old abandoned draft and its placeholder community', :aggregate_failures do
    old = draft
    community_id = old.community&.id

    expect(described_class.perform_now).to include(old.identifier)

    expect(BetterTogether::Platform.find_by(id: old.id)).to be_nil
    expect(BetterTogether::Community.find_by(id: community_id)).to be_nil
  end

  it 'lists without removing on a dry run', :aggregate_failures do
    old = draft

    expect(described_class.perform_now(dry_run: true)).to include(old.identifier)
    expect(BetterTogether::Platform.find_by(id: old.id)).to be_present
  end

  it 'keeps a recent draft' do
    recent = draft(created_at: 1.day.ago)

    expect(described_class.perform_now).not_to include(recent.identifier)
  end

  it 'keeps a draft that was given a real host', :aggregate_failures do
    real = draft(host_url: "https://real-#{SecureRandom.hex(4)}.example.com")

    expect(described_class.perform_now).not_to include(real.identifier)
    expect(BetterTogether::Platform.find_by(id: real.id)).to be_present
  end

  it 'keeps a draft someone has joined', :aggregate_failures do
    joined = draft
    steward = create(:better_together_user, :confirmed)
    role = BetterTogether::Role.find_default('platform_steward', platform: joined)
    joined.person_platform_memberships.create!(member: steward.person, role:, status: 'active')

    expect(described_class.perform_now).not_to include(joined.identifier)
    expect(BetterTogether::Platform.find_by(id: joined.id)).to be_present
  end

  it 'never touches the host platform' do
    host = BetterTogether::Platform.find_by!(host: true)
    host.update_columns(created_at: 90.days.ago) # rubocop:disable Rails/SkipsModelValidations

    expect(described_class.perform_now).not_to include(host.identifier)
  end
end
