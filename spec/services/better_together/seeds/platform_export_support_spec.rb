# frozen_string_literal: true

require 'rails_helper'

# Help requests travel only in the operator's full export, and planting them tells nobody.
RSpec.describe BetterTogether::Seeds::PlatformExport, :no_auth, :support_platforms do
  include ActiveJob::TestHelper

  let(:target) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }
  let(:export_dir) { Dir.mktmpdir('seed-support') }
  let(:export_path) { File.join(export_dir, 'out') }
  let!(:support_request) do
    create(:better_together_support_request, platform: tenant, requester: member.person, subject: 'Please help')
  end

  before do
    BetterTogether::AccessControlBuilder.seed_data(platform: host)
    role = BetterTogether::Role.find_default('platform_steward', platform: host)
    tenant.person_platform_memberships.create!(member: member.person, status: 'active', role:)
    message = create(:better_together_support_message, support_request:, author: member.person, body: 'It broke')
    message.files.attach(io: StringIO.new('log line'), filename: 'log.txt', content_type: 'text/plain')
    support_request.events.create!(action: 'created', actor: member.person)
  end

  after { FileUtils.remove_entry(export_dir) }

  def export(viewer: nil)
    on(tenant) { described_class.call(platform: tenant, destination: export_path, viewer:) }
  end

  def plant = BetterTogether::Seeds::Plant.call(path: export_path, platform: target, apply: true)

  it 'plants requests, threads and history once and sends nothing', :aggregate_failures do
    expect(export.counts).to include(support_request: 1, support_message: 1, support_event: 1)
    ActionMailer::Base.deliveries.clear

    reports = nil
    expect { perform_enqueued_jobs { reports = [plant, plant] } }.not_to change(Noticed::Notification, :count)

    expect(reports.flat_map { |report| Array(report[:errors]) }).to be_empty
    expect(ActionMailer::Base.deliveries).to be_empty
    copy = BetterTogether::SupportRequest.where(platform: target).sole
    expect(copy.subject).to eq('Please help')
    expect(copy.messages.map(&:body)).to eq(['It broke'])
    expect(copy.messages.sole.files.map(&:download)).to eq(['log line'])
    expect(copy.recipient_platform).to eq(target)
    expect(copy.events.map(&:action)).to eq(['created'])
  end

  it 'keeps what was asked of another platform out of the export' do
    create(:better_together_support_request, platform: tenant, requester: tenant_staff.person, subject: 'For operator')

    expect(export.counts).to include(support_request: 1)
  end

  it 'leaves them out of an export made for a viewer' do
    expect(export(viewer: tenant_staff).counts.keys & %i[support_request support_message support_event]).to be_empty
  end
end
