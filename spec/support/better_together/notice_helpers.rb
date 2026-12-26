# frozen_string_literal: true

# Members, addresses and delivery for notice specs.
module NoticeHelpers
  def notice_member(platform, status: 'active', confirmed: true, email: nil)
    attributes = email ? { email: } : {}
    user = confirmed ? create(:better_together_user, :confirmed, **attributes) : create(:better_together_user, **attributes)
    role = BetterTogether::Role.find_default('platform_member', platform:) ||
           BetterTogether::Role.where(resource_type: 'BetterTogether::Platform').first
    platform.person_platform_memberships.create!(member: user.person, role:, status:)
    user
  end

  def notice_organizer(community, user = nil)
    user ||= notice_member(BetterTogether::Platform.find_by(host: true))
    role = BetterTogether::Role.find_by!(identifier: 'community_organizer', resource_type: 'BetterTogether::Community')
    community.person_community_memberships.create!(member: user.person, role:, status: 'active')
    user
  end

  def notice_community_member(community, user)
    role = BetterTogether::Role.find_by!(identifier: 'community_member', resource_type: 'BetterTogether::Community')
    community.person_community_memberships.create!(member: user.person, role:, status: 'active')
    user
  end

  def add_notice_mailing_address(community)
    community.create_contact_detail! unless community.contact_detail
    community.contact_detail.addresses.create!(attributes_for(:better_together_address, postal: true, primary_flag: true))
  end

  def deliver_notice(platform, people, kind: 'outage', **)
    perform_enqueued_jobs do
      BetterTogether::NoticeNotifier.with(
        kind:, platform:, subject: { 'en' => 'Planned outage on Saturday' },
        body: { 'en' => 'The site will be offline for one hour.' }, **
      ).deliver_later(people)
    end
  end

  def notice_mail_to(address)
    ActionMailer::Base.deliveries.reverse.find { |mail| mail.to.include?(address) }
  end

  def notice_unsubscribe_path_from(mail)
    URI.parse(mail['List-Unsubscribe'].value.delete_prefix('<').delete_suffix('>')).path
  end
end

RSpec.configure do |config|
  config.include NoticeHelpers
  config.include ActiveJob::TestHelper, :notices
end
