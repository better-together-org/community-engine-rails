# frozen_string_literal: true

require 'rails_helper'

# Staff stories SUP-S1 to S3.
RSpec.describe 'Support queue', :as_platform_manager, :support_platforms do
  include ActiveJob::TestHelper

  let(:locale) { I18n.default_locale }
  let(:me) { BetterTogether::User.find_by!(email: 'manager@example.test').person }
  let!(:support_request) do
    create(:better_together_support_request, platform: host, requester: member.person, subject: 'Please help')
  end

  # Read from the latest response: the shared helpers cache the first one in each example.
  def page_text = Nokogiri::HTML(response.body).text

  def expect_page_to_include(*texts)
    texts.each { |text| expect(page_text).to include(text) }
  end

  def expect_page_to_exclude(text)
    expect(page_text).not_to include(text)
  end

  it 'SUP-S1 lists, claims, assigns and changes status' do
    colleague = host_staff.person

    get better_together.support_queue_path(locale:)
    expect_page_to_include('Please help')

    post better_together.claim_support_queue_item_path(support_request, locale:)
    expect(support_request.reload.assignee_id).to eq(me.id)

    patch better_together.update_support_queue_item_path(support_request, locale:),
          params: { support_request: { status: 'in_progress', assignee_id: colleague.id } }
    expect(support_request.reload).to have_attributes(status: 'in_progress', assignee_id: colleague.id)
    expect(support_request.events.pluck(:action)).to include('assigned', 'status_changed')
  end

  it 'refuses to assign someone who is not support staff' do
    patch better_together.update_support_queue_item_path(support_request, locale:),
          params: { support_request: { assignee_id: member.person.id } }

    expect(support_request.reload.assignee_id).to be_nil
  end

  it 'filters by status and category' do
    support_request.update!(status: 'resolved')

    get better_together.support_queue_path(locale:)
    expect_page_to_exclude('Please help')

    get better_together.support_queue_path(locale:, status: 'resolved')
    expect_page_to_include('Please help')
  end

  it 'SUP-S2 replies and writes notes the requester never sees' do
    post better_together.support_request_messages_path(support_request, locale:),
         params: { support_message: { body: 'Private thought', kind: 'internal_note' } }
    expect(response).to redirect_to(better_together.support_queue_item_path(support_request, locale:))

    post better_together.support_request_messages_path(support_request, locale:),
         params: { support_message: { body: 'Public answer' } }

    get better_together.support_queue_item_path(support_request, locale:)
    expect_page_to_include('Private thought', 'Public answer')
    expect(Nokogiri::HTML(response.body).css('.support-message-note-label').size).to eq(1)

    logout
    login(member.email, 'SecureTest123!@#')
    get better_together.support_request_path(support_request, locale:)
    expect_page_to_include('Public answer')
    expect_page_to_exclude('Private thought')
  end

  it 'sends staff from the member link to their own view' do
    get better_together.support_request_path(support_request, locale:)

    expect(response).to redirect_to(better_together.support_queue_item_path(support_request, locale:))
  end

  it 'offers the queue in the account menu with the open count' do
    get better_together.support_path(locale:)

    expect(Nokogiri::HTML(response.body).at_css('#nav-support-queue')&.text).to include('1')
  end

  it 'does not show another platform’s requests' do
    other = create(:better_together_support_request, platform: tenant, requester: member.person, subject: 'Elsewhere')

    get better_together.support_queue_path(locale:)
    expect_page_to_exclude('Elsewhere')

    get better_together.support_queue_item_path(other, locale:)
    expect(response).to have_http_status(:not_found)
  end

  it 'refuses the queue to a member', :no_auth do
    login(member.email, 'SecureTest123!@#')

    get better_together.support_queue_path(locale:)
    expect(response).not_to have_http_status(:ok)

    get better_together.support_queue_item_path(support_request, locale:)
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include('Please help')
  end

  it 'keeps a rejected note out of the reply box' do
    post better_together.support_request_messages_path(support_request, locale:),
         params: { support_message: { body: "secret #{'x' * 20_000}", kind: 'internal_note' } }

    dom = Nokogiri::HTML(response.body)
    expect(dom.at_css('#support_message_body').text).not_to include('secret')
    expect(dom.at_css('#support_note_body').text).to include('secret')
  end

  it 'does not put back a status that changed while the page was open' do
    colleague = host_staff.person
    support_request.update!(status: 'open')

    patch better_together.update_support_queue_item_path(support_request, locale:),
          params: { support_request: { status: 'waiting_on_requester', seen_status: 'waiting_on_requester',
                                       assignee_id: colleague.id, seen_assignee_id: '' } }

    expect(support_request.reload).to have_attributes(status: 'open', assignee_id: colleague.id)
  end

  it 'does not move the requester’s list when a note is added' do
    support_request.update_columns(updated_at: 1.month.ago)

    post better_together.support_request_messages_path(support_request, locale:),
         params: { support_message: { body: 'Quiet note', kind: 'internal_note' } }

    expect(support_request.reload.updated_at).to be < 1.week.ago
  end

  it 'says so when the chosen person can no longer be assigned' do
    patch better_together.update_support_queue_item_path(support_request, locale:),
          params: { support_request: { assignee_id: create(:better_together_user).person.id } }

    expect(support_request.reload.assignee_id).to be_nil
    expect(flash[:alert]).to eq(I18n.t('better_together.support.notices.assignee_unavailable'))
  end

  it 'answers an empty update with a bad request' do
    patch better_together.update_support_queue_item_path(support_request, locale:)

    expect(response).to have_http_status(:bad_request)
  end
end
