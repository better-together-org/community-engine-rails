# frozen_string_literal: true

require 'rails_helper'

# @hermetic
RSpec.describe BetterTogether::TenantPlatformProvisioningService do
  def build_steward_user(email:)
    BetterTogether::User.new(
      email:,
      password: 'Secur3Pass!wordXYZ',
      person_attributes: { identifier: "steward-#{SecureRandom.hex(4)}", name: 'New Steward' }
    )
  end

  let(:base_params) do
    {
      name: 'Test Tenant',
      host_url: "https://tenant-#{SecureRandom.hex(6)}.example.com",
      time_zone: 'UTC'
    }
  end

  describe '.call' do
    context 'without admin params' do
      it 'provisions a platform with community and domain' do
        result = described_class.call(**base_params)

        expect(result).to be_success
        expect(result.errors).to be_blank
        expect(result.platform).to be_persisted
        expect(result.platform.name).to eq('Test Tenant')
        expect(result.platform.host).to be(false)
        expect(result.platform.csp_img_src).to include('https://*.tile.openstreetmap.org')
        expect(result.platform.csp_img_src).not_to include('https://unpkg.com')
        expect(result.community).to be_present
        expect(result.admin_user).to be_nil
      end

      it 'auto-creates a PlatformDomain via model callback' do
        result = described_class.call(**base_params)

        expect(result.domain).to be_present
        expect(result.domain.hostname).to be_present
      end
    end

    context 'with admin params' do
      let(:admin_params) do
        {
          email: "admin-#{SecureRandom.hex(4)}@example.com",
          password: 'Secur3Pass!wordXYZ',
          name: 'Admin User'
        }
      end

      it 'creates an admin user with platform and community roles' do
        result = described_class.call(**base_params, admin: admin_params)

        expect(result).to be_success
        expect(result.admin_user).to be_persisted
        expect(result.admin_user.email).to eq(admin_params[:email])

        person = result.admin_user.person
        expect(person.person_platform_memberships.joins(:role)
          .where(better_together_roles: { identifier: 'platform_steward' })
          .where(joinable: result.platform)).to exist
        expect(person.person_community_memberships.joins(:role)
          .where(better_together_roles: { identifier: 'community_governance_council' })
          .where(joinable: result.community)).to exist
        expect(result.admin_user.platform).to eq(result.platform)
        expect(person.platform).to eq(result.platform)
        expect(person.person_platform_memberships.where(joinable: result.platform).pluck(:status)).to all(eq('active'))
        expect(person.person_community_memberships.where(joinable: result.community).pluck(:status))
          .to all(eq('active'))
      end
    end

    context 'when idempotent' do
      it 'returns the existing platform on re-run with same host_url' do
        first  = described_class.call(**base_params)
        second = described_class.call(**base_params)

        expect(second).to be_success
        expect(second.platform.id).to eq(first.platform.id)
      end
    end

    context 'when platform params are invalid' do
      it 'returns a failure result without raising' do
        result = described_class.call(name: '', host_url: '', time_zone: 'UTC')

        expect(result).not_to be_success
        expect(result.errors).to be_present
      end
    end
  end

  describe 'platform-owned navigation' do
    let(:identifiers) { %w[platform-header platform-footer platform-host better-together] }

    it 'seeds the hosted platform its own navigation areas at provisioning' do
      result = described_class.call(**base_params)

      owned = result.platform.navigation_areas.pluck(:identifier)
      expect(owned).to include(*identifiers)
      expect(result.platform.navigation_areas.flat_map(&:navigation_items)).to all(be_present)
    end

    it 'seeds while a person who has not accepted the publishing agreement is the acting agent' do
      draft = BetterTogether::HostedPlatform.create!(
        name: 'Draft', host_url: "https://draft-#{SecureRandom.hex(4)}.pending.invalid",
        privacy: 'private', time_zone: 'Etc/UTC'
      )
      operator = create(:better_together_person)

      Current.set(agent: operator) { described_class.ensure_navigation!(draft) }

      expect(draft.navigation_areas.pluck(:identifier)).to include(*identifiers)
    end

    it 'leaves the host platform navigation untouched' do
      host = BetterTogether::Platform.find_by!(host: true)
      before_ids = host.navigation_areas.order(:id).pluck(:id)

      described_class.call(**base_params)

      expect(host.navigation_areas.order(:id).pluck(:id)).to eq(before_ids)
    end

    it 'does not seed again when the platform is provisioned a second time' do
      first = described_class.call(**base_params)
      count = first.platform.navigation_areas.count

      described_class.call(**base_params)

      expect(first.platform.navigation_areas.reload.count).to eq(count)
    end

    it 'gives two hosted platforms separate areas' do
      one = described_class.call(**base_params).platform
      two = described_class.call(**base_params, host_url: "https://other-#{SecureRandom.hex(6)}.example.com").platform

      expect(one.navigation_areas.pluck(:id) & two.navigation_areas.pluck(:id)).to be_empty
    end

    it 'seeds navigation for a platform created earlier by the setup wizard' do
      platform = create(:better_together_platform, type: 'BetterTogether::HostedPlatform')
      user = build_steward_user(email: "wiz-#{SecureRandom.hex(4)}@example.com")

      described_class.provision_steward_for_existing_platform!(platform:, user:)

      expect(platform.navigation_areas.pluck(:identifier)).to include('platform-header')
    end
  end

  describe '.provision_steward_for_existing_platform!' do
    let(:platform_result) { described_class.call(**base_params) }
    let(:platform) { platform_result.platform }
    let(:steward_email) { "steward-#{SecureRandom.hex(4)}@example.com" }

    it 'saves the user and grants platform_steward + community_governance_council roles' do
      user = described_class.provision_steward_for_existing_platform!(
        platform:, user: build_steward_user(email: steward_email)
      )

      expect(user).to be_persisted
      person = user.person
      expect(person.person_platform_memberships.joins(:role)
        .where(better_together_roles: { identifier: 'platform_steward' })
        .where(joinable: platform)).to exist
      expect(person.person_community_memberships.joins(:role)
        .where(better_together_roles: { identifier: 'community_governance_council' })
        .where(joinable: platform.primary_community)).to exist
    end

    it 'creates the steward account on the new platform, not the platform serving the request' do
      host = configure_host_platform
      user = Current.set(platform: host) do
        described_class.provision_steward_for_existing_platform!(
          platform:, user: build_steward_user(email: steward_email)
        )
      end

      expect(user.reload.platform).to eq(platform)
      expect(user.person.platform).to eq(platform)
    end

    it 'sets the steward as the primary community creator when unset' do
      user = described_class.provision_steward_for_existing_platform!(
        platform:, user: build_steward_user(email: steward_email)
      )

      expect(platform.primary_community.reload.creator).to eq(user.person)
    end

    it 'is idempotent — calling twice for the same person does not duplicate memberships' do
      user = build_steward_user(email: steward_email)
      described_class.provision_steward_for_existing_platform!(platform:, user:)

      persisted_user = BetterTogether::User.find_by(email: steward_email)
      expect do
        described_class.provision_steward_for_existing_platform!(platform:, user: persisted_user)
      end.not_to(change do
        persisted_user.person.person_platform_memberships.where(joinable: platform).count
      end)
    end
  end
end
