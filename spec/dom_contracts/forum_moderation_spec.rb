# frozen_string_literal: true

require 'rails_helper'

# DOM contract for reply states, moderation controls and the evidence shown on a safety case.
RSpec.describe 'Forum moderation DOM contract', :skip_host_setup, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }
  let(:platform) { configure_host_platform }
  let(:manager) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:post_record) do
    create(:better_together_post, platform:, privacy: 'public', published_at: 1.day.ago, pinned_at: Time.current,
                                  locked_at: Time.current)
  end
  let(:author) { create(:better_together_person) }
  let!(:removed) { reply('Gone').tap(&:remove!) }
  let!(:hidden) { reply('Quiet').tap { |comment| comment.hide!(manager.person) } }
  let(:page_html) { Nokogiri::HTML(response.body) }

  before { login(manager.email, 'SecureTest123!@#') }

  def reply(content)
    create(:comment, commentable: post_record, creator: author, platform:, content:)
  end

  it 'marks removed and hidden replies and offers the post controls', :aggregate_failures do
    get better_together.post_path(post_record, locale:)

    expect(page_html.at_css("##{removed.anchor_id} .comment-removed")).to be_present
    expect(page_html.at_css("##{hidden.anchor_id} .comment-hidden")).to be_present
    %w[.post-pinned .post-locked .post-unlock].each do |hook|
      expect(page_html.at_css(".post-moderation #{hook}")).to be_present, hook
    end
    # Pinning belongs to community content managers, not to platform roles.
    expect(page_html.at_css('.post-unpin')).to be_nil
    expect(page_html.at_css('#comments-locked')).to be_present
  end
end
