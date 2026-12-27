# frozen_string_literal: true

require 'rails_helper'

# Stories SUP-H1 to H3 and SUP-O1. The hosted platform is the tenant; the host operates it.
RSpec.describe 'Asking the operator', :no_auth, :support_platforms do
  include ActiveJob::TestHelper

  let(:locale) { I18n.default_locale }
  let(:hostname) { 'tenant.mds.localhost' }
  let(:tenant) { create_platform_on_hostname(hostname) }
  let!(:support_request) do
    create(:better_together_support_request, platform: tenant, requester: member.person, subject: 'Member trouble')
  end
  let!(:reply) do
    create(:better_together_support_message, support_request:, author: member.person, body: 'Copy me')
  end
  let!(:private_reply) do
    create(:better_together_support_message, support_request:, author: member.person, body: 'Leave me here')
  end

  def dom = Nokogiri::HTML(response.body)

  def escalations = BetterTogether::SupportRequest.where(parent_id: support_request.id)

  def system_messages = support_request.messages.kind_system.order(:created_at).map(&:body)

  before do
    create(:better_together_support_message, support_request:, author: tenant_staff.person, kind: 'internal_note',
                                             body: 'Staff only')
  end

  # Each request is made on the named platform's own hostname, signed in as the person given.
  def as(user, on: hostname)
    on_hostname(on) do
      sign_in user
      result = yield
      logout
      result
    end
  end

  def on_host(user, &) = as(user, on: URI.parse(host.host_url).host, &)

  def escalate(note: 'Please look', message_ids: [reply.id])
    as(tenant_staff) do
      perform_enqueued_jobs do
        post better_together.escalate_support_queue_item_path(support_request, locale:),
             params: { escalation: { subject: 'For the operator', note:, message_ids: } }
      end
      response.status
    end
  end

  it 'SUP-H2 copies only what the steward writes and ticks' do
    as(tenant_staff) do
      get better_together.new_escalate_support_queue_item_path(support_request, locale:)
      expect(dom.css('#support-escalation-messages input[type=checkbox]:not([checked])').size).to eq(2)
      expect(dom.text).not_to include('Staff only')
    end

    escalate

    escalation = escalations.sole
    expect(escalation).to have_attributes(recipient_platform_id: host.id, requester_id: tenant_staff.person.id)
    body = escalation.messages.sole.body
    expect(body).to include('Please look', '> Copy me')
    expect(body).not_to include('Leave me here', 'Staff only', member.person.name)
  end

  it 'never copies an internal note, even when its id is sent' do
    escalate(message_ids: [support_request.messages.kind_internal_note.sole.id])

    expect(escalations.sole.messages.sole.body).to eq('Please look')
  end

  it 'asks for something to send' do
    status = escalate(note: '')

    expect(status).to eq(422)
    expect(escalations).to be_empty
  end

  it 'SUP-H3 tells the member when it is escalated and when it is resolved' do
    escalate
    expect(system_messages).to eq([I18n.t('better_together.support.system.request_escalated')])
    expect(member.person.notifications.map { |notice| notice.event.type })
      .to include('BetterTogether::SupportEscalationNotifier')

    BetterTogether::Support::StatusChange.call(request: escalations.sole, status: 'resolved', actor: host_staff.person)
    BetterTogether::Support::StatusChange.call(request: escalations.sole, status: 'closed', actor: host_staff.person)

    expect(system_messages.last).to eq(I18n.t('better_together.support.system.escalation_resolved'))
    expect(system_messages.size).to eq(2)
  end

  it 'says nothing to the member when the steward withdraws the question' do
    escalate
    BetterTogether::Support::StatusChange.call(request: escalations.sole, status: 'closed', actor: tenant_staff.person)

    expect(system_messages).to eq([I18n.t('better_together.support.system.request_escalated')])
  end

  it 'explains when the copied replies are too long and keeps them ticked' do
    reply.update!(body: 'a' * BetterTogether::SupportMessage::MAX_BODY)

    as(tenant_staff) do
      post better_together.escalate_support_queue_item_path(support_request, locale:),
           params: { escalation: { subject: 'For the operator', note: 'Please look', message_ids: [reply.id] } }

      expect(dom.text).to include(I18n.t('better_together.support.notices.escalation_too_long'))
      expect(dom.css('#support-escalation-messages input[checked]').map { |box| box['value'] }).to eq([reply.id])
    end
    expect(escalations).to be_empty
  end

  it 'sends the operator one request when two staff submit at once' do
    first, second = Array.new(2) do
      BetterTogether::Support::Escalation.new(parent: support_request, actor: tenant_staff.person,
                                              subject: 'For the operator', note: 'Please look')
    end

    on(tenant) { expect([first.call, second.call]).to eq([true, false]) }
    expect(escalations.count).to eq(1)
  end

  it 'SUP-H1 lists what was asked of the operator' do
    escalate
    as(tenant_staff) do
      get better_together.operator_support_queue_path(locale:)

      expect(dom.at_css('#ask-operator-btn')).to be_present
      expect(dom.css('#support-operator-list .support-operator-link').map(&:text)).to eq(['For the operator'])
    end
  end

  it 'SUP-O1 shows the operator the new request only' do
    escalate

    on_host(host_staff) do
      get better_together.support_queue_path(locale:)
      expect(dom.text).to include('For the operator')
      expect(dom.text).not_to include('Member trouble')

      get better_together.support_queue_item_path(support_request, locale:)
      expect(response).to have_http_status(:not_found)

      get better_together.operator_support_queue_path(locale:)
      expect(dom.at_css('#support-no-operator')).to be_present
    end
  end

  it 'offers no escalation where no operator can be reached' do
    own_request = create(:better_together_support_request, platform: host, requester: member.person)

    on_host(host_staff) do
      get better_together.support_queue_item_path(own_request, locale:)
      expect(dom.at_css('#escalate-support-request-btn')).to be_nil

      get better_together.new_escalate_support_queue_item_path(own_request, locale:)
      expect(dom.at_css('#support-escalation-form')).to be_nil
    end
  end

  it 'refuses the member and keeps escalation to the staff who handle the request' do
    as(member) do
      get better_together.new_escalate_support_queue_item_path(support_request, locale:)

      expect(response).to have_http_status(:not_found)
    end
  end
end
