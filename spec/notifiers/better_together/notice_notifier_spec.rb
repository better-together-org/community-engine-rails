# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::NoticeNotifier, :notices do
  let(:platform) { configure_host_platform }
  let(:person) { notice_member(platform).person }

  before do
    Current.platform = platform
    add_notice_mailing_address(platform.primary_community)
    ActionMailer::Base.deliveries.clear
  end

  after { Current.platform = nil }

  def deliver(body: 'The site will be offline.', **)
    deliver_notice(platform, [person], **, body: { 'en' => body })
    person.notifications.reorder(created_at: :desc).find { |n| n.event.is_a?(described_class) }
  end

  it 'sends what the live toast and unread badge need, with no markup', :aggregate_failures do
    notification = deliver(body: '<img src=x onerror=alert(1)> offline')
    message = notification.event.build_message(notification)

    expect(message[:identifier]).to be_present
    expect(message[:unread_count]).to eq(person.notifications.unread.count)
    expect(message[:body]).not_to include('<', '>')
  end

  # Runs the email delivery job again, as a job that was still queued or is being retried would.
  def run_queued_email(notification)
    ActionMailer::Base.deliveries.clear
    Noticed::DeliveryMethods::Email.perform_now(:email, Noticed::Notification.find(notification.id))
    notice_mail_to(person.email)
  end

  it 'does not email a queued notice of a kind switched off in the meantime', :aggregate_failures do
    notification = deliver

    expect(run_queued_email(notification)).to be_present
    person.switch_off_notice!('outage')
    expect(run_queued_email(notification)).to be_nil
  end
end
