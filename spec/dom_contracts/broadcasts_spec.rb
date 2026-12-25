# frozen_string_literal: true

require 'rails_helper'

# Stable identifiers the broadcast feature specs, screenshots and styles target.
RSpec.describe 'Broadcast pages DOM contract', :no_auth, :notices, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let(:manager) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:broadcast) { create(:better_together_broadcast, platform:, sender: manager.person) }

  before do
    Current.platform = platform
    add_notice_mailing_address(platform.primary_community)
    login(manager.email, 'SecureTest123!@#')
  end

  def page_ids
    Nokogiri::HTML(response.body).css('[id]').map { |node| node['id'] }
  end

  it 'identifies the list and its entries' do
    broadcast
    get better_together.broadcasts_path(locale:)

    expect(page_ids).to include('broadcasts-index', 'new-broadcast-link', 'broadcasts-list',
                                ActionView::RecordIdentifier.dom_id(broadcast))
  end

  it 'identifies the compose form' do
    get better_together.new_broadcast_path(locale:)

    expect(page_ids).to include('broadcast-new', 'broadcast-form', 'broadcast_kind', 'broadcast-audience-hint',
                                'broadcast_community_ids', 'broadcast_person_ids', 'broadcast-people-hint',
                                'broadcast-save')
  end

  it 'identifies the preview and send controls' do
    get better_together.broadcast_path(broadcast, locale:)

    expect(page_ids).to include('broadcast-show', 'broadcast-summary', 'broadcast-status',
                                'broadcast-recipient-count', 'broadcast-preview', 'broadcast-mailing-address',
                                'broadcast-edit-link', 'broadcast-test', 'broadcast-send-form', 'send_confirm',
                                'broadcast-send', 'broadcast-schedule-form', 'scheduled_at', 'broadcast-schedule')
  end
end
