# frozen_string_literal: true

require 'rails_helper'

# Member support stories SUP-M1 to M3 and staff notice S3.
RSpec.describe 'Support requests', :as_user, :support_platforms do
  include ActiveJob::TestHelper

  let(:locale) { I18n.default_locale }
  let(:me) { BetterTogether::User.find_by!(email: 'user@example.test').person }
  let(:create_params) do
    { locale:, support_request: { subject: 'Cannot post', category: 'technical', body: 'The button does nothing.' } }
  end

  def my_request(**attributes)
    create(:better_together_support_request, platform: host, requester: me, **attributes)
  end

  it 'SUP-M1 opens a request with a category and a file' do
    file = Rack::Test::UploadedFile.new(StringIO.new('log line'), 'text/plain', original_filename: 'log.txt')
    params = create_params.deep_merge(support_request: { files: [file] })

    expect { post better_together.support_requests_path(locale:), params: params }
      .to change(BetterTogether::SupportRequest, :count).by(1)

    created = BetterTogether::SupportRequest.order(:created_at).last
    expect(created).to have_attributes(requester_id: me.id, category: 'technical', status: 'open',
                                       recipient_platform_id: host.id)
    expect(created.messages.first.files).to be_attached
    expect(response).to redirect_to(better_together.support_request_path(created, locale:))
  end

  it 'SUP-S3 tells support staff without repeating what was written' do
    staff = host_staff.person

    perform_enqueued_jobs { post better_together.support_requests_path(locale:), params: create_params }

    expect(staff.notifications.map { |notification| notification.event.type })
      .to include('BetterTogether::SupportRequestOpenedNotifier')
    mail = ActionMailer::Base.deliveries.find { |sent| sent.to.include?(staff.email) }
    expect(mail.body.encoded).not_to include('The button does nothing')
    expect(mail.subject).not_to include('Cannot post')
  end

  it 'shows the errors and creates nothing without a category' do
    expect { post better_together.support_requests_path(locale:), params: create_params.deep_merge(support_request: { category: '' }) }
      .not_to change(BetterTogether::SupportRequest, :count)

    expect(response).to have_http_status(:unprocessable_content)
  end

  it 'SUP-M2 lists own requests, replies, closes and reopens' do
    request = my_request(status: 'resolved', subject: 'My own thing')

    get better_together.support_requests_path(locale:)
    expect_html_content('My own thing')

    post better_together.support_request_messages_path(request, locale:), params: { support_message: { body: 'Still broken' } }
    expect(request.reload.status).to eq('open')

    post better_together.close_support_request_path(request, locale:)
    expect(request.reload).to have_attributes(status: 'closed', closed_at: be_present)

    post better_together.support_request_messages_path(request, locale:), params: { support_message: { body: 'More' } }
    expect(request.messages.count).to eq(1)

    post better_together.reopen_support_request_path(request, locale:)
    expect(request.reload.status).to eq('open')
  end

  it 'SUP-M3 never shows internal notes or another person’s request' do
    request = my_request
    create(:better_together_support_message, support_request: request, kind: 'internal_note', body: 'Staff whisper')
    other = create(:better_together_support_request, platform: host, requester: member.person, subject: 'Not yours')

    get better_together.support_request_path(request, locale:)
    expect_no_html_content('Staff whisper')

    get better_together.support_requests_path(locale:)
    # The shared helpers cache the first response of an example, so parse this one afresh.
    expect(Nokogiri::HTML(response.body).text).not_to include('Not yours')

    get better_together.support_request_path(other, locale:)
    expect(response).to have_http_status(:not_found)

    post better_together.support_request_messages_path(other, locale:), params: { support_message: { body: 'hi' } }
    expect(response).to have_http_status(:not_found)
    expect(other.messages).to be_empty
  end

  it 'serves a file only to someone who may read its message' do
    request = my_request
    message = create(:better_together_support_message, support_request: request, author: me)
    message.files.attach(io: StringIO.new('secret log'), filename: 'log.txt', content_type: 'text/plain')
    note = create(:better_together_support_message, support_request: request, kind: 'internal_note')
    note.files.attach(io: StringIO.new('staff only'), filename: 'n.txt', content_type: 'text/plain')
    allow(BetterTogether::ContentSecurity::BlobAccessPolicy).to receive(:catch_all_releasable?).and_return(true)

    get better_together.file_support_request_message_path(request, message, file_id: message.files.first.id, locale:)
    expect(response.body).to eq('secret log')

    get better_together.file_support_request_message_path(request, note, file_id: note.files.first.id, locale:)
    expect(response.body).not_to include('staff only')
  end

  it 'offers the help page to a visitor without an account', :no_auth do
    get better_together.support_path(locale:)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('support-hub-sign-in')
  end

  it 'shows support notices on the notifications page' do
    staff = host_staff
    perform_enqueued_jobs { post better_together.support_requests_path(locale:), params: create_params }

    logout
    login(staff.email, 'SecureTest123!@#')
    get better_together.notifications_path(locale:)

    expect(response).to have_http_status(:ok)
    expect_html_content(I18n.t('better_together.support.notifications.request_opened'))
  end

  it 'sends a signed-out person to sign in, not to a missing page', :no_auth do
    get better_together.support_request_path(SecureRandom.uuid, locale:)

    expect(response).to redirect_to(better_together.new_user_session_path(locale:))
  end

  it 'keeps what was typed when a reply is rejected' do
    file = Rack::Test::UploadedFile.new(StringIO.new('x'), 'application/zip', original_filename: 'a.zip')

    post better_together.support_request_messages_path(my_request, locale:),
         params: { support_message: { body: 'My long explanation', files: [file] } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include('My long explanation')
  end

  it 'emails in the recipient’s language and moves the request up the list' do
    me.update!(locale: 'fr')
    request = my_request
    request.update_columns(updated_at: 1.month.ago)

    perform_enqueued_jobs do
      BetterTogether::Support::ReplyCreator.new(
        message: request.messages.new(body: 'Answer', author: host_staff.person)
      ).call
    end

    mail = ActionMailer::Base.deliveries.find { |sent| sent.to.include?(me.email) }
    expect(mail.subject).to eq(I18n.t('better_together.support.notifications.staff_replied', locale: :fr))
    expect(request.reload.updated_at).to be > 1.minute.ago
  end

  it 'tells staff when a member reopens, and keeps the resolved time on close' do
    staff = host_staff.person
    request = my_request(status: 'resolved', resolved_at: 1.day.ago)

    post better_together.close_support_request_path(request, locale:)
    expect(request.reload.resolved_at).to be_present

    perform_enqueued_jobs { post better_together.reopen_support_request_path(request, locale:) }
    expect(staff.notifications.map { |notification| notification.event.type })
      .to include('BetterTogether::SupportRequestOpenedNotifier')
  end

  it 'shows a file that is still being checked without a link' do
    message = create(:better_together_support_message, support_request: my_request, author: me)
    message.files.attach(io: StringIO.new('log'), filename: 'log.txt', content_type: 'text/plain')
    allow(BetterTogether::ContentSecurity::BlobAccessPolicy).to receive(:catch_all_releasable?).and_return(false)

    get better_together.support_request_path(message.support_request, locale:)

    expect(response.body).to include('support-file-unavailable')
  end

  it 'tells the operator when a colleague of the asker replies' do
    operator = host_staff.person
    request = create(:better_together_support_request, platform: tenant, requester: tenant_staff.person)
    colleague = support_staff_of(tenant).person

    perform_enqueued_jobs do
      BetterTogether::Support::ReplyCreator.new(message: request.messages.new(body: 'More detail', author: colleague)).call
    end

    expect(operator.notifications.map { |notification| notification.event.type })
      .to include('BetterTogether::SupportReplyNotifier')
  end
end
