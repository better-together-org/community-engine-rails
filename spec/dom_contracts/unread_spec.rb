# frozen_string_literal: true

require 'rails_helper'

# DOM contract for new and unread markers.
RSpec.describe 'Unread markers DOM contract', :skip_host_setup, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }
  let(:platform) { configure_host_platform }
  let(:user) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let!(:post_record) { create(:better_together_post, platform:, privacy: 'public', published_at: 1.day.ago) }

  def switch_forum_views(rollout)
    platform.update!(feature_gate_rollouts: platform.feature_gate_rollouts.to_h.merge('forum_views' => rollout))
  end

  # Each request is read afresh.
  def page_html
    Nokogiri::HTML(response.body)
  end

  before do
    switch_forum_views('stable')
    login(user.email, 'SecureTest123!@#')
  end

  after { switch_forum_views('off') }

  it 'marks unread replies and links the first', :aggregate_failures do
    post better_together.read_post_path(post_record.id, locale:)
    fresh = create(:comment, commentable: post_record, platform:, content: 'Fresh')

    post better_together.view_preferences_path(locale:),
         params: { key: 'index_view', view_type: 'topics', allowed: %w[card topics] }
    get better_together.posts_path(locale:)
    expect(page_html.at_css('.topic-unread')['href']).to end_with("##{fresh.anchor_id}")

    get better_together.post_path(post_record, locale:)
    expect(page_html.at_css("##{fresh.anchor_id} .comment-unread")).to be_present
    expect(page_html.at_css('#first-unread-link')['href']).to eq("##{fresh.anchor_id}")
  end

  it 'records nothing by serving the page, which may only be a preload', :aggregate_failures do
    get better_together.post_path(post_record, locale:)

    expect(page_html.at_css('#read-mark')['data-better_together--read-mark-url-value']).to end_with('/read')
    expect(BetterTogether::PostReadState.where(post: post_record)).to be_empty
  end
end
