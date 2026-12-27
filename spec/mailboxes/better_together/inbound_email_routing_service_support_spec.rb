# frozen_string_literal: true

require 'rails_helper'

# Email stories SUP-E1 to E3: raw messages through Action Mailbox.
RSpec.describe BetterTogether::InboundEmailRoutingService, :no_auth, :support_platforms do
  include ActiveJob::TestHelper

  let(:domain) { host.primary_platform_domain&.hostname || URI.parse(host.host_url).host }

  # Screening is covered by its own specs; here it gives its verdict, so routing can be followed.
  let(:verdict) { 'clean' }

  before do
    host.update!(allow_inbound_mail: true)
    result = { 'content_item' => { 'aggregate_verdict' => verdict }, 'findings' => [], 'records' => [] }
    runner = instance_double(BetterTogether::ContentSecurity::DeterministicScanRunner, call: result)
    allow(BetterTogether::ContentSecurity::DeterministicScanRunner).to receive(:new).and_return(runner)
  end

  def deliver(to:, from: 'pat@example.test', subject: 'Cannot sign in', body: 'Please help me.', headers: nil)
    raw = [
      "From: Pat <#{from}>", "To: #{to}", "Subject: #{subject}", "Message-ID: <#{SecureRandom.uuid}@example.test>",
      headers, 'MIME-Version: 1.0', 'Content-Type: text/plain; charset=UTF-8', '', body
    ].compact.join("\n")
    inbound = ActionMailbox::InboundEmail.create_and_extract_message_id!(raw)
    perform_enqueued_jobs { BetterTogether::InboundEmailRoutingService.new(inbound).route! }
  end

  def filed = BetterTogether::SupportRequest.where(source: 'email')

  def reply_address
    ActionMailer::Base.deliveries.last.header['Reply-To'].to_s
  end

  it 'SUP-E1 creates an unconfirmed request and sends one confirmation' do
    expect { deliver(to: "support@#{domain}") }.to change { ActionMailer::Base.deliveries.size }.by(1)

    expect(filed.sole).to have_attributes(status: 'unconfirmed', subject: 'Cannot sign in', category: 'other',
                                          guest_email: 'pat@example.test')
    expect(ActionMailer::Base.deliveries.last.header['Reply-To']).to be_nil
  end

  it 'SUP-E3 ignores automatic mail and neither saves nor answers it' do
    ['Auto-Submitted: auto-replied', 'Precedence: bulk', 'List-Id: <news.example.test>'].each do |header|
      expect { deliver(to: "support@#{domain}", headers: header) }.not_to(change { ActionMailer::Base.deliveries.size })
    end
    deliver(to: "support@#{domain}", from: 'mailer-daemon@example.test')

    expect(filed).to be_empty
  end

  it 'reads accented text from an encoded single-part mail as UTF-8' do
    deliver(to: "support@#{domain}", headers: 'Content-Transfer-Encoding: quoted-printable',
            body: 'Un probl=C3=A8me =C3=A0 la connexion.')

    body = filed.sole.messages.sole.body
    expect(body).to eq('Un problème à la connexion.')
    expect(body.encoding).to eq(Encoding::UTF_8)
  end

  it 'does not let a full mail queue close the public form' do
    stub_const('BetterTogether::Support::PublicIntake::PER_PLATFORM_PER_HOUR', 1)
    deliver(to: "support@#{domain}")
    web = BetterTogether::SupportRequest.new(platform: host, source: 'public', status: 'unconfirmed',
                                             category: 'other', subject: 'Help', guest_name: 'Sam',
                                             guest_email: 'sam@example.test')

    expect(BetterTogether::Support::PublicIntake.new(request: web, body: 'Help').call).to eq(:accepted)
    expect(web).to be_persisted
  end

  context 'when screening holds the mail' do
    let(:verdict) { 'review_required' }

    it 'SUP-E3 creates nothing and sends nothing' do
      expect { deliver(to: "support@#{domain}") }.not_to(change { ActionMailer::Base.deliveries.size })
      expect(filed).to be_empty
    end
  end

  context 'with a confirmed guest request and a staff answer' do
    let(:staff) { host_staff }
    let!(:support_request) do
      create(:better_together_support_request, platform: host, requester: nil, source: 'email',
                                               guest_name: 'Pat', guest_email: 'pat@example.test')
    end

    before do
      perform_enqueued_jobs do
        BetterTogether::Support::ReplyCreator.new(
          message: support_request.messages.new(body: 'Try a reset', author: staff.person)
        ).call
      end
    end

    it 'SUP-E2 adds a reply to the thread, without the quoted text or the private link' do
      body = "It worked.\nhttps://example.test/en/support/guest?token=secret\n\nOn Tuesday someone wrote:\n> Try a reset"

      deliver(to: reply_address, body:)
      deliver(to: reply_address, body: 'And thank you.') if reply_address.present?

      bodies = support_request.messages.where(source: 'email').map(&:body)
      expect(bodies.first).to eq('It worked.')
      expect(support_request.messages.where(source: 'email').map(&:from_guest?)).to all(be(true))
      expect(bodies.join).not_to include('token=secret')
    end

    it 'SUP-E2 refuses the wrong sender, an altered address and a closed request' do
      address = reply_address

      deliver(to: address, from: 'mallory@example.test')
      deliver(to: address.sub('reply+', 'reply+x'))
      support_request.update!(status: 'closed')
      deliver(to: address)

      expect(support_request.messages.where(source: 'email')).to be_empty
    end

    it 'SUP-E2 refuses an expired address' do
      address = reply_address
      travel 31.days

      deliver(to: address)

      expect(support_request.messages.where(source: 'email')).to be_empty
    end
  end

  it 'SUP-E2 lets staff and members answer each other by email' do
    member_user = member
    staff_user = host_staff
    support_request = create(:better_together_support_request, platform: host, requester: member_user.person)

    perform_enqueued_jobs do
      BetterTogether::Support::ReplyCreator.new(
        message: support_request.messages.new(body: 'Question', author: member_user.person)
      ).call
    end
    mail = ActionMailer::Base.deliveries.reverse.find { |sent| sent.to.include?(staff_user.email) }
    deliver(to: mail.header['Reply-To'].to_s, from: staff_user.email, body: 'Staff answer by email')

    expect(support_request.messages.where(source: 'email').map(&:author_id)).to eq([staff_user.person.id])
    expect(support_request.messages.where(source: 'email').map(&:from_guest?)).to eq([false])
  end
end
