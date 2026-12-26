# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the report link in the conversation menu.
RSpec.describe 'Conversation menu DOM contract', :as_user, type: :request do
  let(:viewer) { find_or_create_test_user('user@example.test', 'SecureTest123!@#', :user).person }
  let(:partner) { create(:better_together_person, privacy: 'private') }
  let(:conversation) { create(:better_together_conversation, creator: partner, participants: [partner, viewer]) }

  def report_links
    get better_together.conversation_path(conversation, locale: I18n.default_locale)
    Nokogiri::HTML(response.body).css('.conversation-details a.conversation-report-participant')
  end

  it 'links to the report form for a participant whose profile is closed' do
    expect(report_links.map { |link| link['href'] }).to contain_exactly(include(partner.id))
  end

  it 'adds no link for participants whose profile the viewer can open' do
    partner.update!(privacy: 'public')

    expect(report_links).to be_empty
  end
end
