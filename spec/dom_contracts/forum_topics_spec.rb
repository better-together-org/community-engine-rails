# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the topics view of the posts index.
RSpec.describe 'Forum topics DOM contract', :skip_host_setup, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }
  let(:platform) { configure_host_platform }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:user) { create(:better_together_user, :confirmed, password: 'SecureTest123!@#') }
  let!(:post_record) do
    create(:better_together_post, platform:, community:, privacy: 'public', published_at: 1.day.ago,
                                  pinned_at: Time.current)
  end
  let(:page_html) { Nokogiri::HTML(response.body) }

  before do
    platform.update!(feature_gate_rollouts: { 'forum_views' => 'stable' })
    create(:better_together_person_community_membership, joinable: community, member: user.person, status: 'active')
    grant_content_publishing_agreement(user.person)
    login(user.email, 'SecureTest123!@#')
    post better_together.view_preferences_path(locale:),
         params: { key: 'index_view', view_type: 'topics', allowed: %w[card topics] }
    get better_together.posts_path(locale:, community_id: community.slug)
  end

  it 'exposes the list, a row per topic and its parts', :aggregate_failures do
    row = page_html.at_css("#topics-list li##{ActionView::RecordIdentifier.dom_id(post_record, :topic)}")

    expect(row).to be_present
    %w[.topic-pinned .topic-title .topic-categories .topic-posters .topic-replies .topic-last-activity time].each do |hook|
      expect(row.at_css(hook)).to be_present, hook
    end
    expect(page_html.at_css('#start-topic-btn')).to be_present
  end
end
