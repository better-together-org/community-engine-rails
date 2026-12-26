# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::InboundEmailRoutingService do
  def build_inbound_email(raw_source)
    ActionMailbox::InboundEmail.create_and_extract_message_id!(raw_source)
  end

  def create_tenant(community:, domain:)
    platform = create(:better_together_platform, community:, host_url: "https://#{domain}")
    platform.platform_domains.find_or_create_by!(hostname: domain) do |platform_domain|
      platform_domain.primary = true
      platform_domain.active = true
    end
    platform
  end

  def build_scanner_runner(results)
    Struct.new(:results, :payloads) do
      def call(payload)
        payloads << payload.deep_dup
        results.fetch(payloads.length - 1, results.last)
      end
    end.new(results, [])
  end

  def raw_mail(to:, from: 'sender@example.test', subject: 'Test subject', body: 'Plain body')
    <<~MAIL
      From: Sender Example <#{from}>
      To: #{to}
      Subject: #{subject}
      Message-ID: <#{SecureRandom.uuid}@example.test>
      MIME-Version: 1.0
      Content-Type: text/plain; charset=UTF-8

      #{body}
    MAIL
  end

  def multipart_mail(to:, attachments:, from: 'sender@example.test', subject: 'Test subject', body: 'Plain body')
    boundary = "BOUNDARY-#{SecureRandom.uuid}"
    attachment_parts = attachments.map { |attachment| multipart_attachment_part(boundary, attachment) }.join

    <<~MAIL
      From: Sender Example <#{from}>
      To: #{to}
      Subject: #{subject}
      Message-ID: <#{SecureRandom.uuid}@example.test>
      MIME-Version: 1.0
      Content-Type: multipart/mixed; boundary="#{boundary}"

      --#{boundary}
      Content-Type: text/plain; charset=UTF-8

      #{body}
      #{attachment_parts}
      --#{boundary}--
    MAIL
  end

  def multipart_attachment_part(boundary, attachment)
    <<~PART
      --#{boundary}
      Content-Type: #{attachment.fetch(:content_type)}
      Content-Disposition: attachment; filename="#{attachment.fetch(:filename)}"
      Content-Transfer-Encoding: 7bit

      #{attachment.fetch(:body)}
    PART
  end

  def scanner_result(verdict: 'clean', finding_summary: nil)
    # Matches the real shape produced by RuleEngine.build_finding: summary lives under
    # evidence, not as a flat top-level key. MailScreeningService#summary_for reads it
    # via finding.dig('evidence', 'summary').
    finding = finding_summary.present? ? [{ 'evidence' => { 'summary' => finding_summary } }] : []

    {
      'content_item' => { 'aggregate_verdict' => verdict },
      'findings' => finding,
      'records' => [{ 'record_type' => 'content_item', 'aggregate_verdict' => verdict }]
    }
  end

  it 'routes membership request aliases into membership requests' do
    community = create(:better_together_community, name: 'Email Routed Community', allow_membership_requests: true)
    platform = create_tenant(community:, domain: 'tenant-a.example.test')
    platform.update!(allow_membership_requests: true)
    inbound_email = build_inbound_email(raw_mail(to: "requests+#{community.slug}@tenant-a.example.test", body: 'Please let me join'))
    scanner_runner = build_scanner_runner([scanner_result])

    expect do
      described_class.new(inbound_email, scanner_runner:).route!
    end.to change(BetterTogether::Joatu::MembershipRequest, :count).by(1)
    expect(BetterTogether::InboundEmailMessage.count).to eq(1)

    message = BetterTogether::InboundEmailMessage.last
    request = BetterTogether::Joatu::MembershipRequest.last
    expect(message).to be_status_routed
    expect(message).to be_route_kind_membership_request
    expect(message.platform).to eq(platform)
    expect(message.target).to eq(community)
    expect(message).to be_screening_state_passed
    expect(message.screening_verdict).to eq('clean')
    expect(message.routed_record).to eq(request)
    expect(request.requestor_email).to eq('sender@example.test')
  end

  it 'stores community aliases as inbound messages' do
    community = create(:better_together_community, name: 'Community Inbox')
    platform = create_tenant(community:, domain: 'tenant-b.example.test')
    inbound_email = build_inbound_email(raw_mail(to: "community+#{community.slug}@tenant-b.example.test"))
    scanner_runner = build_scanner_runner([scanner_result])

    expect do
      described_class.new(inbound_email, scanner_runner:).route!
    end.to change(BetterTogether::InboundEmailMessage, :count).by(1)

    message = BetterTogether::InboundEmailMessage.last
    expect(message).to be_route_kind_community
    expect(message).to be_status_received
    expect(message).to be_screening_state_passed
    expect(message.platform).to eq(platform)
    expect(message.target).to eq(community)
  end

  it 'stores agent aliases against tenant-scoped robots before global fallbacks' do
    tenant_community = create(:better_together_community, name: 'Tenant Scoped Agents')
    platform = create_tenant(community: tenant_community, domain: 'tenant-c.example.test')
    create(:better_together_robot, :global, identifier: 'helper-bot', name: 'Global Helper Bot')
    robot = create(:better_together_robot, platform:, identifier: 'helper-bot', name: 'Tenant Helper Bot')
    inbound_email = build_inbound_email(raw_mail(to: "agent+#{robot.identifier}@tenant-c.example.test"))
    scanner_runner = build_scanner_runner([scanner_result])

    described_class.new(inbound_email, scanner_runner:).route!

    message = BetterTogether::InboundEmailMessage.last
    expect(message).to be_route_kind_agent
    expect(message.platform).to eq(platform)
    expect(message.target).to eq(robot)
  end

  it 'routes agent aliases to people only when they belong to the tenant platform and the sender is that person' do
    tenant_community = create(:better_together_community, name: 'Tenant Member Agents')
    platform = create_tenant(community: tenant_community, domain: 'tenant-d.example.test')
    person = create(:better_together_person, identifier: 'member-agent')
    create(:better_together_person_platform_membership, member: person, joinable: platform, status: 'active')
    inbound_email = build_inbound_email(raw_mail(to: 'agent+member-agent@tenant-d.example.test', from: person.email))
    scanner_runner = build_scanner_runner([scanner_result])

    described_class.new(inbound_email, scanner_runner:).route!

    message = BetterTogether::InboundEmailMessage.last
    expect(message).to be_route_kind_agent
    expect(message.platform).to eq(platform)
    expect(message.target).to eq(person)
  end

  it 'rejects agent aliases when the sender does not match the resolved person (impersonation guard)' do
    tenant_community = create(:better_together_community, name: 'Tenant Member Agents Guard')
    platform = create_tenant(community: tenant_community, domain: 'tenant-e.example.test')
    person = create(:better_together_person, identifier: 'member-agent-guard')
    create(:better_together_person_platform_membership, member: person, joinable: platform, status: 'active')
    inbound_email = build_inbound_email(
      raw_mail(to: 'agent+member-agent-guard@tenant-e.example.test', from: 'someone-else@example.test')
    )
    scanner_runner = build_scanner_runner([scanner_result])

    described_class.new(inbound_email, scanner_runner:).route!

    message = BetterTogether::InboundEmailMessage.last
    expect(message).to be_route_kind_unresolved
    expect(message.target).to be_nil
  end

  it 'rejects requests+ aliases when the community has not enabled membership requests' do
    community = create(:better_together_community, name: 'Requests Disabled', allow_membership_requests: false)
    create_tenant(community:, domain: 'tenant-requests-disabled.example.test')
    inbound_email = build_inbound_email(raw_mail(to: "requests+#{community.slug}@tenant-requests-disabled.example.test"))
    scanner_runner = build_scanner_runner([scanner_result])

    expect do
      described_class.new(inbound_email, scanner_runner:).route!
    end.not_to change(BetterTogether::Joatu::MembershipRequest, :count)

    message = BetterTogether::InboundEmailMessage.last
    expect(message).to be_route_kind_unresolved
    expect(message.target).to be_nil
  end

  it 'rejects all inbound-mail alias kinds when the platform has disabled inbound mail' do
    community = create(:better_together_community, name: 'Inbound Mail Disabled')
    platform = create_tenant(community:, domain: 'tenant-mail-disabled.example.test')
    platform.update!(allow_inbound_mail: false)
    inbound_email = build_inbound_email(raw_mail(to: "community+#{community.slug}@tenant-mail-disabled.example.test"))
    scanner_runner = build_scanner_runner([scanner_result])

    described_class.new(inbound_email, scanner_runner:).route!

    message = BetterTogether::InboundEmailMessage.last
    expect(message).to be_route_kind_unresolved
    expect(message.target).to be_nil
  end

  it 'rejects aliases for unmapped recipient domains' do
    inbound_email = build_inbound_email(raw_mail(to: 'unknown@example.test'))
    scanner_runner = build_scanner_runner([scanner_result])

    expect do
      described_class.new(inbound_email, scanner_runner:).route!
    end.to change(BetterTogether::InboundEmailMessage, :count).by(1)

    message = BetterTogether::InboundEmailMessage.last
    expect(message).to be_route_kind_unresolved
    expect(message).to be_status_rejected
    # platform_id is NOT NULL at the DB level, so PlatformScoped's
    # assign_current_platform_if_available before_validation callback falls back
    # to the host platform when no tenant platform resolves for the recipient domain.
    expect(message.platform).to eq(BetterTogether::Platform.find_by(host: true))
    expect(message.target).to be_nil
    expect(BetterTogether::Joatu::MembershipRequest.count).to eq(0)
  end

  it 'rejects cross-tenant community aliases instead of leaking across platforms' do
    first_community = create(:better_together_community, name: 'Tenant One')
    first_platform = create_tenant(community: first_community, domain: 'tenant-one.example.test')
    second_community = create(:better_together_community, name: 'Tenant Two')
    create_tenant(community: second_community, domain: 'tenant-two.example.test')
    inbound_email = build_inbound_email(raw_mail(to: "community+#{second_community.slug}@tenant-one.example.test"))
    scanner_runner = build_scanner_runner([scanner_result])

    described_class.new(inbound_email, scanner_runner:).route!

    message = BetterTogether::InboundEmailMessage.last
    expect(message).to be_route_kind_unresolved
    expect(message).to be_status_rejected
    expect(message.platform).to eq(first_platform)
    expect(message.target).to be_nil
  end

  it 'holds membership requests before downstream creation when screening requires review' do
    community = create(:better_together_community, name: 'Held Membership Requests', allow_membership_requests: true)
    platform = create_tenant(community:, domain: 'tenant-hold.example.test')
    platform.update!(allow_membership_requests: true)
    inbound_email = build_inbound_email(raw_mail(to: "requests+#{community.slug}@tenant-hold.example.test"))
    scanner_runner = build_scanner_runner(
      [scanner_result(verdict: 'review_required', finding_summary: 'High-risk attachment detected')]
    )

    expect do
      described_class.new(inbound_email, scanner_runner:).route!
    end.not_to change(BetterTogether::Joatu::MembershipRequest, :count)

    message = BetterTogether::InboundEmailMessage.last
    expect(message).to be_status_received
    expect(message).to be_screening_state_held
    expect(message.screening_verdict).to eq('review_required')
    expect(message.content_screening_summary).to include('High-risk attachment detected')
  end

  it 'screens attachment metadata alongside the email body before routing' do
    community = create(:better_together_community, name: 'Attachment Intake')
    create_tenant(community:, domain: 'tenant-attachments.example.test')
    inbound_email = build_inbound_email(
      multipart_mail(
        to: "requests+#{community.slug}@tenant-attachments.example.test",
        attachments: [{ filename: 'dangerous.exe', content_type: 'application/octet-stream', body: 'payload' }]
      )
    )
    scanner_runner = build_scanner_runner(
      [scanner_result, scanner_result(verdict: 'review_required', finding_summary: 'Executable attachment detected')]
    )

    described_class.new(inbound_email, scanner_runner:).route!

    expect(scanner_runner.payloads.length).to eq(2)
    expect(scanner_runner.payloads.first.dig(:source, :surface)).to eq('mail')
    expect(scanner_runner.payloads.second.dig(:object, :filename)).to eq('dangerous.exe')

    message = BetterTogether::InboundEmailMessage.last
    expect(message).to be_screening_state_held
    expect(message.content_security_records).not_to be_empty
  end

  it 'routes reply+ aliases into a new comment and consumes the token' do
    community = create(:better_together_community, name: 'Reply Routing Tenant')
    platform = create_tenant(community:, domain: 'tenant-reply-route.example.test')
    person, post = replier_and_post_on(platform)
    token = BetterTogether::InboundEmailReplyToken.issue!(
      recipient: person, repliable: post, notification_type: 'comment_added', platform:
    )
    inbound_email = build_inbound_email(
      raw_mail(to: token.reply_address('tenant-reply-route.example.test'), from: person.email, body: 'Thanks, replying by email!')
    )
    scanner_runner = build_scanner_runner([scanner_result])

    expect do
      described_class.new(inbound_email, scanner_runner:).route!
    end.to change(BetterTogether::Comment, :count).by(1)

    comment = BetterTogether::Comment.last
    message = BetterTogether::InboundEmailMessage.last
    expect(comment.commentable).to eq(post)
    expect(comment.creator).to eq(person)
    expect(comment.content).to eq('Thanks, replying by email!')
    expect(message).to be_route_kind_reply
    expect(message).to be_status_routed
    expect(message.routed_record).to eq(comment)
    expect(token.reload).to be_consumed
  end

  it 'does not create a comment when a reply+ token is reused' do
    community = create(:better_together_community, name: 'Reply Routing Reuse Guard')
    platform = create_tenant(community:, domain: 'tenant-reply-reuse.example.test')
    person, post = replier_and_post_on(platform)
    token = BetterTogether::InboundEmailReplyToken.issue!(
      recipient: person, repliable: post, notification_type: 'comment_added', platform:
    )
    token.consume!
    inbound_email = build_inbound_email(
      raw_mail(to: token.reply_address('tenant-reply-reuse.example.test'), from: person.email)
    )
    scanner_runner = build_scanner_runner([scanner_result])

    expect do
      described_class.new(inbound_email, scanner_runner:).route!
    end.not_to change(BetterTogether::Comment, :count)

    message = BetterTogether::InboundEmailMessage.last
    expect(message).to be_route_kind_unresolved
  end

  it 'refuses a reply the form would refuse, and leaves the token unused', :aggregate_failures do
    community = create(:better_together_community, name: 'Reply Refusal Tenant')
    platform = create_tenant(community:, domain: 'tenant-reply-refused.example.test')
    person, post = replier_and_post_on(platform)
    post.create_comment_config!(permission: 'disabled')
    token = BetterTogether::InboundEmailReplyToken.issue!(
      recipient: person, repliable: post, notification_type: 'comment_added', platform:
    )
    inbound_email = build_inbound_email(
      raw_mail(to: token.reply_address('tenant-reply-refused.example.test'), from: person.email)
    )

    expect do
      described_class.new(inbound_email, scanner_runner: build_scanner_runner([scanner_result])).route!
    end.not_to change(BetterTogether::Comment, :count)

    expect(BetterTogether::InboundEmailMessage.last).to be_status_rejected
    expect(token.reload).not_to be_consumed
  end

  def replier_and_post_on(platform)
    user = create(:better_together_user, :confirmed)
    grant_content_publishing_agreement(user.person)
    # A public post only counts as public on a public platform and community.
    platform.update!(privacy: 'public')
    platform.community.update!(privacy: 'public')
    post = create(:better_together_post, platform:, community: platform.community, privacy: 'public',
                                         published_at: 1.day.ago)
    [user.person, post]
  end
end
