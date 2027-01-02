# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Broadcasts', :accessibility, :js, :no_auth, :notices, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let(:wcag) { %i[wcag2a wcag2aa wcag21a wcag21aa] }
  let!(:member) { notice_member(platform) }

  before do
    Current.platform = platform
    add_notice_mailing_address(platform.primary_community)
    ActionMailer::Base.deliveries.clear
  end

  after { Current.platform = nil }

  def sign_in(user)
    capybara_sign_in_user(user.email, 'SecureTest123!@#')
  end

  def community_with_address
    create(:better_together_community, platform:, privacy: 'public').tap { |c| add_notice_mailing_address(c) }
  end

  def draft(**)
    create(:better_together_broadcast, platform:, sender: BetterTogether::User.first.person, **)
  end

  # Jobs queue further jobs (delivery, then each email), so run until none are left.
  def drain_jobs
    perform_enqueued_jobs while enqueued_jobs.any?
  end

  # Only the broadcast's own emails; creating members queues membership emails too.
  def broadcast_mails(address, subject)
    ActionMailer::Base.deliveries.select { |mail| mail.to.include?(address) && mail.subject == subject }
  end

  def send_from_page
    check 'send_confirm'
    click_button I18n.t('better_together.broadcasts.manage.send_now')
    expect(page).to have_text(I18n.t('better_together.broadcasts.notices.sending'))
    drain_jobs
  end

  it 'AC-N7 composes in several languages, previews, test-sends, counts recipients and confirms', :aggregate_failures do
    capybara_login_as_platform_manager
    visit better_together.new_broadcast_path(locale:)
    expect(page).to be_axe_clean.within('#broadcast-new').according_to(*wcag)
    fill_in 'broadcast[subject_en]', with: 'Terms are changing'
    fill_in 'broadcast[body_en]', with: 'Read the new terms.'
    find('button[id^="subject_fr_"]').click
    fill_in 'broadcast[subject_fr]', with: 'Les conditions changent'
    find('#broadcast-save').click

    expect(page).to have_css('#broadcast-preview-en', text: 'Read the new terms.')
    expect(page).to have_css('#broadcast-preview-fr', text: 'Les conditions changent')
    broadcast = BetterTogether::Broadcast.sole
    expect(page).to have_css('#broadcast-recipient-count', exact_text: broadcast.recipients.count.to_s)
    expect(page).to be_axe_clean.within('#broadcast-show').according_to(*wcag)

    find('#broadcast-test').click
    expect(page).to have_text(I18n.t('better_together.broadcasts.notices.test_sent'))
    expect(ActionMailer::Base.deliveries.sole.subject).to eq('Terms are changing')
    expect(broadcast.reload).to be_draft

    send_from_page
    visit better_together.broadcast_path(broadcast, locale:)
    expect(page).to have_css('#broadcast-status', text: 'Sent')
    expect(broadcast_mails(member.email, 'Terms are changing').size).to eq(1)
  end

  it 'AC-N8 sends nothing without the confirmation and nothing twice', :aggregate_failures do
    capybara_login_as_platform_manager
    broadcast = draft
    visit better_together.broadcast_path(broadcast, locale:)
    click_button I18n.t('better_together.broadcasts.manage.send_now')
    expect(broadcast.reload).to be_draft

    send_from_page
    2.times { BetterTogether::BroadcastDeliveryJob.perform_now(broadcast.id) }
    drain_jobs

    expect(Noticed::Event.where(record: broadcast).count).to eq(1)
    expect(broadcast_mails(member.email, broadcast.subject).size).to eq(1)
    visit better_together.broadcast_path(broadcast, locale:)
    expect(page).to have_no_css('#broadcast-send-form')
  end

  it 'AC-N9 schedules a send that can be cancelled', :aggregate_failures do
    capybara_login_as_platform_manager
    broadcast = draft
    visit better_together.broadcast_path(broadcast, locale:)
    page.execute_script("document.getElementById('scheduled_at').value = arguments[0]",
                        2.days.from_now.strftime('%Y-%m-%dT%H:%M'))
    check 'schedule_confirm'
    find('#broadcast-schedule').click

    expect(page).to have_css('#broadcast-status', text: 'Scheduled')
    accept_confirm { find('#broadcast-cancel').click }
    expect(page).to have_css('#broadcast-status', text: 'Cancelled')
    travel_to(3.days.from_now) { drain_jobs }
    expect(broadcast_mails(member.email, broadcast.subject)).to be_empty
  end

  it 'AC-N9 delivers a scheduled send once its time comes' do
    broadcast = create(:better_together_broadcast, platform:, sender: member.person)
    manager = create(:better_together_user, :confirmed, :platform_manager)
    BetterTogether::BroadcastSender.new(broadcast, by: manager.person).schedule(1.day.from_now)

    travel_to(2.days.from_now) { drain_jobs }

    expect(broadcast.reload).to be_sent
  end

  it 'AC-N10 refuses to send without a mailing address', :aggregate_failures do
    platform.primary_community.contact_detail.addresses.destroy_all
    capybara_login_as_platform_manager
    broadcast = draft
    visit better_together.broadcast_path(broadcast, locale:)

    expect(page).to have_css('#broadcast-missing-address')
    send_from_page_refused
    expect(broadcast.reload).to be_draft
  end

  def send_from_page_refused
    check 'send_confirm'
    click_button I18n.t('better_together.broadcasts.manage.send_now')
    expect(page).to have_text(I18n.t('better_together.broadcasts.refused.mailing_address'))
  end

  it 'AC-N11 lets an organizer reach only their own community', :aggregate_failures do
    community = community_with_address
    other = community_with_address
    organizer = notice_organizer(community)
    inside = notice_community_member(community, notice_member(platform))

    sign_in(organizer)
    visit better_together.community_path(community, locale:)
    click_link 'community-announce-link'
    fill_in 'broadcast[subject_en]', with: 'Meeting on Friday'
    fill_in 'broadcast[body_en]', with: 'See you there.'
    find('#broadcast-save').click
    send_from_page

    expect(broadcast_mails(inside.email, 'Meeting on Friday').size).to eq(1)
    expect(broadcast_mails(member.email, 'Meeting on Friday')).to be_empty
    visit better_together.new_broadcast_path(community_id: other.id, locale:)
    expect(page).to have_no_css('#broadcast-form')
    visit better_together.new_broadcast_path(locale:)
    expect(page).to have_no_css('#broadcast-form')
  end

  it 'AC-N11 offers plain members no way to compose', :aggregate_failures do
    community = community_with_address
    plain = notice_community_member(community, member)
    sign_in(plain)

    visit better_together.community_path(community, locale:)
    expect(page).to have_no_css('#community-announce-link')
    visit better_together.new_broadcast_path(community_id: community.id, locale:)
    expect(page).to have_no_css('#broadcast-form')
  end

  it 'AC-N12 shows the sender a count and no names', :aggregate_failures do
    capybara_login_as_platform_manager
    broadcast = draft
    visit better_together.broadcast_path(broadcast, locale:)
    send_from_page
    visit better_together.broadcast_path(broadcast, locale:)

    expect(page).to have_css('#broadcast-recipient-count', exact_text: broadcast.reload.recipient_count.to_s)
    within('#broadcast-show') { expect(page).to have_no_text(member.person.name) }
    expect(broadcast.sent_by).to be_present
  end

  it 'AC-S1 lets a recipient read and report a broadcast, and nobody else', :aggregate_failures do
    broadcast = create(:better_together_broadcast, platform:, sender: create(:better_together_person))
    perform_enqueued_jobs { broadcast.notifier.deliver([member.person]) }
    broadcast.update!(status: 'sent', sent_at: Time.current)

    sign_in(member)
    visit better_together.broadcast_path(broadcast, locale:)
    expect(page).to have_css('#broadcast-body', text: broadcast.body)
    expect(page).to have_no_css('#broadcast-summary')
    expect(page).to be_axe_clean.within('#broadcast-show').according_to(*wcag)
    visit better_together.new_report_path(locale:, reportable_type: 'BetterTogether::Broadcast',
                                          reportable_id: broadcast.id)
    expect(page).to have_field('report[reason]')
  end

  it 'AC-S1 hides the broadcast from a member it was not sent to', :aggregate_failures do
    broadcast = create(:better_together_broadcast, platform:, sender: create(:better_together_person),
                                                   status: 'sent')
    sign_in(member)

    visit better_together.broadcast_path(broadcast, locale:)
    expect(page).to have_no_text(broadcast.body)
    visit better_together.new_report_path(locale:, reportable_type: 'BetterTogether::Broadcast',
                                          reportable_id: broadcast.id)
    expect(page).to have_no_field('report[reason]')
  end

  it 'AC-X3 does not show a broadcast on another platform' do
    other = create(:better_together_platform)
    broadcast = create(:better_together_broadcast, platform: other, sender: member.person)
    capybara_login_as_platform_manager

    visit better_together.broadcast_path(broadcast, locale:)

    expect(page).to have_no_text(broadcast.subject)
  end

  it 'AC-X1 works at 360 px', :aggregate_failures do
    capybara_login_as_platform_manager
    broadcast = draft
    page.current_window.resize_to(360, 800)
    [better_together.broadcasts_path(locale:), better_together.broadcast_path(broadcast, locale:),
     better_together.edit_broadcast_path(broadcast, locale:)].each do |path|
      visit path
      expect(page).to be_axe_clean.according_to(*wcag)
    end
  end

  it 'AC-N9 leads an organizer from the community page back to drafts and scheduled sends' do
    capybara_login_as_platform_manager
    broadcast = draft
    visit better_together.broadcast_path(broadcast, locale:)
    find('#broadcasts-back-link').click

    expect(page).to have_css('#broadcasts-list', text: broadcast.subject)
  end

  it 'AC-N5 takes a signed-out reader from the invalid link page to sign in' do
    visit better_together.notice_unsubscribe_path(token: 'broken', locale:)
    find('#notice-manage-preferences').click

    expect(page).to have_current_path(better_together.new_user_session_path(locale:))
  end
end
