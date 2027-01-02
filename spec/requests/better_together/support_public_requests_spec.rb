# frozen_string_literal: true

require 'rails_helper'

# Public stories SUP-P1 to P3.
RSpec.describe 'Support without an account', :no_auth, :support_platforms do
  include ActiveJob::TestHelper

  let(:locale) { I18n.default_locale }
  let(:form) do
    { guest_name: 'Pat', guest_email: 'pat@example.test', category: 'sign_in_account',
      subject: 'Locked out', body: 'I cannot get in.' }
  end

  # Read from the latest response: the shared helpers cache the first one in each example.
  def dom = Nokogiri::HTML(response.body)

  def submit(overrides = {})
    get better_together.new_support_contact_path(locale:)
    token = dom.at_css('input[name="bot_defense[token]"]')['value']
    travel 5.seconds
    perform_enqueued_jobs do
      post better_together.support_contact_path(locale:),
           params: { support_request: form.merge(overrides), bot_defense: { token: } }
    end
  end

  def confirmation_token
    mail = ActionMailer::Base.deliveries.reverse.find { |sent| sent.to.include?('pat@example.test') }
    link = links_in(mail).find { |href| href.include?('/support/guest') }
    Rack::Utils.parse_query(URI.parse(link).query).fetch('token')
  end

  def links_in(mail) = Nokogiri::HTML((mail.html_part || mail).body.decoded).css('a').filter_map { |a| a['href'] }

  def support_notices(person)
    person.notifications.reload.map { |notice| notice.event.type }.grep(/Support/)
  end

  def filed = BetterTogether::SupportRequest.where(source: 'public')

  it 'SUP-P1 files without signing in and SUP-P2 keeps it from staff until confirmed' do
    staff = host_staff.person

    submit
    expect(response).to redirect_to(better_together.support_contact_sent_path(locale:))
    support_request = filed.sole
    expect(support_request).to have_attributes(status: 'unconfirmed', recipient_platform_id: host.id)
    expect(support_notices(staff)).to be_empty
    expect(ActionMailer::Base.deliveries.last.body.encoded).not_to include('Locked out', 'I cannot get in')

    token = confirmation_token
    get better_together.support_guest_request_path(token:, locale:)
    expect(dom.at_css('#confirm-support-request-btn')).to be_present
    expect(support_request.reload).to be_status_unconfirmed

    perform_enqueued_jobs { post better_together.confirm_support_guest_request_path(locale:), params: { token: } }
    expect(support_request.reload).to be_status_open
    expect(support_notices(staff)).to eq(['BetterTogether::SupportRequestOpenedNotifier'])
  end

  it 'shows markup from a guest as the text they typed' do
    markup = '<a href="https://evil.example">reset here</a><img src="https://evil.example/pixel">'
    submit(body: markup)
    get better_together.support_guest_request_path(token: confirmation_token, locale:)

    expect(dom.css('.support-message-body a, .support-message-body img')).to be_empty
    expect(dom.at_css('.support-message-body').text).to include(markup)
  end

  it 'asks before a guest closes a request' do
    submit
    token = confirmation_token
    post better_together.confirm_support_guest_request_path(locale:), params: { token: }
    get better_together.support_guest_request_path(token:, locale:)

    expect(dom.at_css('form:has(#close-support-request-btn)')['data-turbo-confirm'])
      .to eq(I18n.t('better_together.support_requests.show.close_confirm'))
  end

  it 'SUP-P3 reads answers and replies through the private link, never seeing notes' do
    submit
    token = confirmation_token
    support_request = filed.sole
    post better_together.confirm_support_guest_request_path(locale:), params: { token: }
    staff = host_staff.person
    create(:better_together_support_message, support_request:, author: staff, body: 'Staff whisper',
                                             kind: 'internal_note')

    perform_enqueued_jobs do
      BetterTogether::Support::ReplyCreator.new(
        message: support_request.messages.new(body: 'Try a reset', author: staff)
      ).call
    end
    expect(ActionMailer::Base.deliveries.last.to).to include('pat@example.test')

    post better_together.reply_support_guest_request_path(locale:),
         params: { token: confirmation_token, support_message: { body: 'That worked' } }
    get better_together.support_guest_request_path(token:, locale:)

    expect(dom.text).to include('Try a reset', 'That worked')
    expect(dom.text).not_to include('Staff whisper')
    expect(response.headers['Referrer-Policy']).to eq('strict-origin')
    expect(dom.at_css('body')['data-link-metrics-url']).to be_nil

    post better_together.close_support_guest_request_path(locale:), params: { token: }
    expect(support_request.reload).to be_status_closed
  end

  it 'refuses an altered or expired link' do
    submit
    token = confirmation_token

    get better_together.support_guest_request_path(token: "#{token}x", locale:)
    expect(response).to have_http_status(:not_found)
    expect(dom.at_css('#support-link-expired')).to be_present

    travel 31.days
    post better_together.confirm_support_guest_request_path(locale:), params: { token: }
    expect(response).to have_http_status(:not_found)
    expect(filed.sole).to be_status_unconfirmed
  end

  it 'SUP-P1 rejects a submission without the bot challenge' do
    post better_together.support_contact_path(locale:), params: { support_request: form }

    expect(response).to have_http_status(:unprocessable_content)
    expect(filed).to be_empty
  end

  it 'caps confirmations per address while answering the same way' do
    4.times { submit }

    expect(response).to redirect_to(better_together.support_contact_sent_path(locale:))
    expect(filed.count).to eq(3)
  end

  it 'stays usable when the platform is private' do
    host.update!(privacy: 'private')

    get better_together.support_path(locale:)
    expect(response).to have_http_status(:ok)

    submit
    get better_together.support_guest_request_path(token: confirmation_token, locale:)
    expect(dom.at_css('#confirm-support-request-btn')).to be_present
  end

  it 'does not sign a deleted staff answer with the asker name' do
    submit
    token = confirmation_token
    post better_together.confirm_support_guest_request_path(locale:), params: { token: }
    create(:better_together_support_message, support_request: filed.sole, author: host_staff.person, body: 'Try a reset')
      .update_columns(author_id: nil)

    get better_together.support_guest_request_path(token:, locale:)

    names = dom.css('.support-message-author').map { |node| node.text.strip }
    expect(names).to eq(['Pat', I18n.t('better_together.support_requests.show.unknown_author')])
  end

  it 'says so, rather than dropping the request, when the platform takes no more' do
    stub_const('BetterTogether::Support::PublicIntake::PER_PLATFORM_PER_HOUR', 1)
    submit
    submit(guest_email: 'sam@example.test')

    expect(response).to have_http_status(:too_many_requests)
    expect(dom.text).to include(I18n.t('better_together.support.notices.busy'))
    expect(filed.count).to eq(1)
  end

  it 'opens a request once however often it is confirmed' do
    staff = host_staff.person
    submit
    stale = BetterTogether::SupportRequest.find(filed.sole.id)

    perform_enqueued_jobs do
      BetterTogether::Support::GuestConfirmation.call(filed.sole)
      BetterTogether::Support::GuestConfirmation.call(stale)
    end

    expect(support_notices(staff)).to eq(['BetterTogether::SupportRequestOpenedNotifier'])
    expect(filed.sole.events.where(action: 'confirmed').count).to eq(1)
  end

  it 'removes requests left unconfirmed for a week' do
    submit
    travel 8.days

    BetterTogether::Support::PurgeUnconfirmedJob.perform_now

    expect(filed).to be_empty
  end

  it 'links to the form from help and sign-in pages' do
    get better_together.support_path(locale:)
    expect(dom.at_css('#public-support-btn')).to be_present

    get better_together.new_user_session_path(locale:)
    expect(dom.at_css('#trouble-signing-in-link')).to be_present
  end

  it 'shows a guest the notices about their request, never internal notes' do
    guest = create(:better_together_support_request, platform: host, requester: nil, source: 'public',
                                                     guest_name: 'Sam', guest_email: 'sam@example.test')
    create(:better_together_support_message, support_request: guest, kind: 'system', body: 'Passed on')
    create(:better_together_support_message, support_request: guest, author: host_staff.person, kind: 'internal_note',
                                             body: 'Staff only')

    get better_together.support_guest_request_path(locale:, token: guest.generate_token_for(:guest_access))

    expect(response.body).to include('Passed on')
    expect(response.body).not_to include('Staff only')
  end
end
