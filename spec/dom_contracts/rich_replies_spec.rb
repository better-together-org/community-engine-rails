# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the rich reply form and the reply-to reference.
RSpec.describe 'Rich replies DOM contract', :skip_host_setup, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:locale) { I18n.default_locale }
  let(:platform) { configure_host_platform }
  let(:user) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:post_record) { create(:better_together_post, platform:, privacy: 'public', published_at: 1.day.ago) }
  let!(:first) { create(:comment, commentable: post_record, platform:, content: 'Who has seeds?') }
  let!(:answer) { create(:comment, commentable: post_record, platform:, content: 'I do', reply_to: first) }
  let(:page_html) { Nokogiri::HTML(response.body) }

  def switch_rich_replies(rollout)
    platform.update!(feature_gate_rollouts: platform.feature_gate_rollouts.to_h.merge('rich_replies' => rollout))
  end

  before do
    switch_rich_replies('stable')
    login(user.email, 'SecureTest123!@#')
  end

  after { switch_rich_replies('off') }

  it 'offers the editor, names the answered reply and links back to it', :aggregate_failures do
    get better_together.post_path(post_record, locale:, reply_to: first.id)

    expect(page_html.at_css('#new_comment trix-editor#comment_rich_content')).to be_present
    expect(page_html.at_css('#new_comment #comment-answering')).to be_present
    expect(page_html.at_css("#new_comment input[name='comment[reply_to_id]']")['value']).to eq(first.id)
    thread = "##{ActionView::RecordIdentifier.dom_id(first, :thread)}"
    expect(page_html.at_css("#{thread} ##{ActionView::RecordIdentifier.dom_id(first, :replies)} ##{answer.anchor_id}"))
      .to be_present
    expect(page_html.at_css("#{thread} details.comment-replies[open] summary")).to be_present
    link = page_html.at_css("##{answer.anchor_id} .comment-in-reply-to a")
    expect(link['href']).to eq("##{first.anchor_id}")
  end
end
