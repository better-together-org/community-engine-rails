# frozen_string_literal: true

# A host platform that operates one hosted platform, with support staff on each.
RSpec.shared_context 'with support platforms' do
  let(:host) { BetterTogether::Platform.find_by!(host: true) }
  let(:tenant) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform', host: false) }
  let(:member) { create(:better_together_user, :confirmed) }
  let(:host_staff) { support_staff_of(host) }
  let(:tenant_staff) { support_staff_of(tenant) }

  def support_staff_of(platform, role: 'platform_tech_support')
    # Idempotent: a test database may hold only some of the host roles.
    BetterTogether::AccessControlBuilder.seed_data(platform: host)
    user = create(:better_together_user, :confirmed)
    platform.person_platform_memberships.create!(
      member: user.person, role: BetterTogether::Role.find_default(role, platform: host), status: 'active'
    )
    user
  end

  def on(platform, &)
    Current.set(platform:, &)
  end
end

RSpec.configure do |config|
  config.include_context 'with support platforms', :support_platforms
end
