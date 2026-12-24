# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'New and unread discussions', :accessibility, :js, :no_auth, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let(:password) { 'SecureTest123!@#' }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let!(:author) { member }
  let!(:reader) { member }
  let!(:post_record) do
    create(:better_together_post, platform:, community:, privacy: 'public', title: 'Garden plans',
                                  creator: author.person, published_at: 1.day.ago)
  end
  let(:row) { "##{ActionView::RecordIdentifier.dom_id(post_record, :topic)}" }

  before do
    Current.platform = platform
    switch_forum_views('stable')
  end

  after do
    switch_forum_views('off')
    Current.platform = nil
  end

  def member
    user = create(:better_together_user, :confirmed, password:)
    grant_content_publishing_agreement(user.person)
    user
  end

  def switch_forum_views(rollout)
    platform.update!(feature_gate_rollouts: platform.feature_gate_rollouts.to_h.merge('forum_views' => rollout))
  end

  def sign_in(user)
    Capybara.reset_sessions!
    capybara_sign_in_user(user.email, password)
  end

  def open_topics
    visit better_together.posts_path(locale:)
    unless page.has_css?('#topics-list', wait: 1)
      click_button I18n.t('better_together.view_switcher.change_view')
      click_button I18n.t('better_together.view_switcher.button_label',
                          view: I18n.t('better_together.view_switcher.types.topics'))
    end
    expect(page).to have_css(row)
  end

  def open_discussion
    visit better_together.post_path(post_record, locale:)
    expect(page).to have_css('.comments-section')
    wait_until_read
  end

  def wait_until_read
    expect(page).to have_css('#read-mark[data-read-marked]', visible: :all)
  end

  def expect_no_axe_violations
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  def reply(content, at: Time.current)
    create(:comment, commentable: post_record, creator: author.person, platform:, content:, created_at: at)
  end

  it 'AC-F18 marks a new topic, then unread replies, and jumps to the first of them', :aggregate_failures do
    reply('Already there', at: 2.hours.ago)
    sign_in(reader)
    open_topics
    within(row) { expect(page).to have_css('.topic-new') }
    expect_no_axe_violations

    # Opened from its title, which Turbo preloads on hover.
    find("#{row} .topic-title").hover
    find("#{row} .topic-title").click
    wait_until_read
    expect(page).to have_no_css('.comment-unread')
    first = reply('Arrived later')
    reply('And another')

    open_topics
    within(row) do
      expect(page).to have_no_css('.topic-new')
      expect(page).to have_css('.topic-unread', text: I18n.t('better_together.posts.topic.unread', count: 2))
    end
    expect_no_axe_violations
    find("#{row} .topic-unread").click

    expect(page).to have_css("##{first.anchor_id} .comment-unread")
    expect(page).to have_css('.comment-unread', count: 2)
    expect(page).to have_css("#first-unread-link[href='##{first.anchor_id}']")
    expect(page.current_url).to end_with("##{first.anchor_id}")
    expect_no_axe_violations
    wait_until_read

    within("##{first.anchor_id}") do
      find('.bt-content-actions__trigger').click
      click_link I18n.t('better_together.comments.answer')
    end
    expect(page).to have_css('#comment-answering')
    expect(page).to have_css('.comment-unread', count: 2)

    open_topics
    within(row) { expect(page).to have_no_css('.topic-unread') }
  end

  it 'AC-F18 keeps what one person has read from everyone else', :aggregate_failures do
    sign_in(reader)
    open_discussion
    sign_in(author)
    reply('Note to self')
    open_topics

    within(row) { expect(page).to have_no_css('.topic-unread, .topic-new') }
    expect(BetterTogether::PostReadState.where(post: post_record).pluck(:person_id)).to eq([reader.person.id])
    expect(BetterTogether::PostReadStatePolicy.new(author, BetterTogether::PostReadState.sole).show?).to be(false)
  end

  it 'AC-F18 records nothing while the topics view is off', :aggregate_failures do
    switch_forum_views('off')
    sign_in(reader)
    visit better_together.post_path(post_record, locale:)

    expect(page).to have_css('.comments-section')
    expect(page).to have_no_css('#read-mark', visible: :all)
    expect(BetterTogether::PostReadState.where(post: post_record)).to be_empty
  end
end
