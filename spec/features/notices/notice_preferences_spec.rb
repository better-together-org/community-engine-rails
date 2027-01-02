# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Switchable notices', :accessibility, :js, :no_auth, :notices, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let!(:member) { notice_member(platform) }
  let(:wcag) { %i[wcag2a wcag2aa wcag21a wcag21aa] }

  before do
    Current.platform = platform
    add_notice_mailing_address(platform.primary_community)
    ActionMailer::Base.deliveries.clear
  end

  after { Current.platform = nil }

  def sign_in_member(user = member)
    capybara_sign_in_user(user.email, 'SecureTest123!@#')
  end

  it 'AC-N1 delivers to members who never opened settings, in the app and by email, including later members',
     :aggregate_failures do
    deliver_notice(platform, BetterTogether::NoticeAudience.for(platform))
    later = notice_member(platform)
    deliver_notice(platform, BetterTogether::NoticeAudience.for(platform))

    expect(notice_mail_to(later.email)).to be_present
    expect(ActionMailer::Base.deliveries.count { |m| m.to.include?(member.email) }).to eq(2)
    sign_in_member(later)
    visit better_together.notifications_path(locale: I18n.default_locale)
    expect(page).to have_text('Planned outage on Saturday')
    expect(page).to have_text('The site will be offline for one hour.')
    expect(page).to be_axe_clean.according_to(*wcag)
  end

  it 'AC-N2 gives nothing to pending, unconfirmed or other-platform people', :aggregate_failures do
    pending_user = notice_member(platform, status: 'pending')
    unconfirmed = notice_member(platform, confirmed: false)
    elsewhere = notice_member(create(:better_together_platform))

    audience = BetterTogether::NoticeAudience.for(platform)
    deliver_notice(platform, audience)

    expect(audience).to include(member.person)
    expect(audience).not_to include(pending_user.person, unconfirmed.person, elsewhere.person)
    [pending_user, unconfirmed, elsewhere].each { |user| expect(notice_mail_to(user.email)).to be_nil }
    sign_in_member(elsewhere)
    visit better_together.notifications_path(locale: I18n.default_locale)
    expect(page).to have_no_text('Planned outage on Saturday')
  end

  it 'AC-N3 stops only the kind switched off on the settings page', :aggregate_failures do
    sign_in_member
    visit better_together.settings_path(locale: I18n.default_locale)
    find('#preferences-tab').click
    expect(page).to have_css('#preferences.show.active #notice-preferences')
    expect(page).to be_axe_clean.within('#notice-preferences').according_to(*wcag)
    toggle = find('#person_notify_on_outages')
    toggle.click
    toggle.ancestor('.preference-field-wrapper').click_button('Save')
    expect(page).to have_text(I18n.t('better_together.settings.index.preferences.saved'))
    expect(member.person.reload.notify_on_outages).to be(false)

    deliver_notice(platform, [member.person.reload])
    expect(notice_mail_to(member.email)).to be_nil
    deliver_notice(platform, [member.person], kind: 'security')
    expect(notice_mail_to(member.email)).to be_present
    expect(member.person.notifications.count { |n| n.event.is_a?(BetterTogether::NoticeNotifier) }).to eq(1)
  end

  it 'AC-N4 keeps the in-app notice when all email is off' do
    member.person.update!(notify_by_email: false)
    deliver_notice(platform, [member.person])

    expect(notice_mail_to(member.email)).to be_nil
    sign_in_member
    visit better_together.notifications_path(locale: I18n.default_locale)
    expect(page).to have_text('Planned outage on Saturday')
  end

  it 'AC-N5 unsubscribes from the email link after a confirm, without signing in', :aggregate_failures do
    deliver_notice(platform, [member.person])
    path = notice_unsubscribe_path_from(notice_mail_to(member.email))

    visit path
    expect(page).to have_css('#notice-unsubscribe-question', text: 'planned outage notices')
    expect(page).to have_no_text(member.email)
    expect(page).to be_axe_clean.according_to(*wcag)
    expect(member.person.reload.notify_on_outages).to be(true)

    within('#notice-unsubscribe') { click_button 'Unsubscribe' }
    expect(page).to have_css('#notice-unsubscribed')
    expect(page).to be_axe_clean.according_to(*wcag)
    expect(member.person.reload.notify_on_outages).to be(false)
    expect(member.person.notify_on_security).to be(true)
  end

  it 'AC-N5 refuses altered and expired links', :aggregate_failures do
    token = BetterTogether::NoticeUnsubscribeToken.generate(person: member.person, kind: 'outage', platform:)
    visit better_together.notice_unsubscribe_path(token: "#{token}x", locale: I18n.default_locale)
    expect(page).to have_css('#notice-unsubscribe-invalid')
    expect(page).to be_axe_clean.according_to(*wcag)

    travel_to(2.years.from_now) do
      visit better_together.notice_unsubscribe_path(token:, locale: I18n.default_locale)
      expect(page).to have_css('#notice-unsubscribe-invalid')
    end
    expect(member.person.reload.notify_on_outages).to be(true)
  end

  it 'AC-N6 names the sender, shows the mailing address and offers unsubscribe on every notice email',
     :aggregate_failures do
    deliver_notice(platform, [member.person])
    mail = notice_mail_to(member.email)

    expect(mail['From'].display_names).to eq([platform.name])
    expect(mail['List-Unsubscribe-Post'].value).to eq('List-Unsubscribe=One-Click')
    expect(mail.text_part.decoded).to include('62 Broadway')
    expect(mail.html_part.decoded).to include('62 Broadway', 'notice-unsubscribe-link')

    visit better_together.settings_path(locale: I18n.default_locale)
    page.execute_script('document.open(); document.write(arguments[0]); document.close();', mail.html_part.decoded)
    expect(page).to have_css('#notice-unsubscribe-link')
    expect(page).to be_axe_clean.within('#notice-footer').according_to(*wcag)
  end

  it 'AC-N6 sends no notice email while the sender has no mailing address' do
    platform.primary_community.contact_detail.addresses.destroy_all
    deliver_notice(platform, [member.person])

    expect(notice_mail_to(member.email)).to be_nil
  end
end
