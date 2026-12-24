# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Following and muting', :accessibility, :js, :no_auth, :notices, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let(:wcag) { %i[wcag2a wcag2aa wcag21a wcag21aa] }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:category) { create(:category, platform:, name: 'Announcements') }
  let!(:reader) { joined_member }
  let!(:author) { joined_member }
  let!(:topic) { publish('Garden plans', community:) }

  before do
    Current.platform = platform
    add_notice_mailing_address(platform.primary_community)
    ActionMailer::Base.deliveries.clear
  end

  after { Current.platform = nil }

  def joined_member(in_community: community)
    user = notice_member(platform)
    notice_community_member(in_community, user)
    grant_content_publishing_agreement(user.person)
    user
  end

  def publish(title, community:, privacy: 'community', creator: author.person, categories: [category])
    perform_enqueued_jobs do
      create(:better_together_post, platform:, community:, privacy:, title:, creator:, categories:,
                                    published_at: 1.minute.ago)
    end
  end

  def reply(post, user, words)
    perform_enqueued_jobs do
      BetterTogether::ReplyCreator.new(commentable: post, user:, content: words).call
    end
  end

  def sign_in(user)
    capybara_sign_in_user(user.email, 'SecureTest123!@#')
  end

  def followed_notices(user)
    user.person.notifications.reload.map(&:event)
        .select { |event| event.is_a?(BetterTogether::NoticeNotifier) && event.kind == 'followed' }
  end

  def expect_accessible
    expect(page).to be_axe_clean.within('main').according_to(*wcag)
  end

  it 'AC-N13 tells a category follower about new posts in that community only', :aggregate_failures do
    other_community = create(:better_together_community, platform:, privacy: 'public')
    notice_community_member(other_community, reader)

    sign_in(reader)
    visit better_together.community_path(community, locale:)
    click_button 'Follow new posts in Announcements'
    expect(page).to have_button('Stop following Announcements')
    expect_accessible

    publish('Seed swap', community:)
    publish('Elsewhere', community: other_community)

    expect(followed_notices(reader).map(&:title)).to eq(['New post: Seed swap'])
    visit better_together.notifications_path(locale:)
    expect(page).to have_text('New post: Seed swap')
    expect(page).to have_no_text('Elsewhere')
    expect(notice_mail_to(reader.email).subject).to include('New post: Seed swap')
  end

  it 'AC-N14 watches on request or on replying, and stays stopped', :aggregate_failures do
    sign_in(reader)
    visit better_together.post_path(topic, locale:)
    click_button 'Follow replies'
    expect(page).to have_button('Stop following replies')
    expect_accessible

    reply(topic, author, 'First answer')
    expect(followed_notices(reader).map(&:title)).to eq(['New reply in Garden plans'])

    click_button 'Stop following replies'
    expect(page).to have_button('Follow replies')
    reply(topic, reader, 'My own reply')
    reply(topic, author, 'Second answer')
    expect(followed_notices(reader).size).to eq(1)

    replier = joined_member
    reply(topic, replier, 'Count me in')
    reply(topic, author, 'Welcome')
    expect(followed_notices(replier).size).to eq(1)
  end

  it 'AC-N15 mutes one community\'s announcements and leaves others on', :aggregate_failures do
    other_community = create(:better_together_community, platform:, privacy: 'public', name: 'Harbour')
    notice_community_member(other_community, reader)

    sign_in(reader)
    visit better_together.community_path(community, locale:)
    click_button 'Mute announcements'
    expect(page).to have_button('Turn announcements on')
    expect_accessible

    [community, other_community].each do |home|
      broadcast = create(:better_together_broadcast, platform:, community: home, sender: author.person,
                                                     status: 'sending', sent_by: notice_organizer(home).person)
      perform_enqueued_jobs { BetterTogether::BroadcastDeliveryJob.perform_later(broadcast.id) }
    end

    received = reader.person.notifications.reload.map { |note| note.event.record }.grep(BetterTogether::Broadcast)
    expect(received.map(&:community)).to eq([other_community])
  end

  it 'AC-N16 never tells about hidden posts, blocked people or your own action, and only once',
     :aggregate_failures do
    second = create(:category, platform:, name: 'Events')
    [category, second].each do |followed|
      BetterTogether::Follow.create!(platform:, person: reader.person, followable: followed, community:)
    end
    BetterTogether::Follow.create!(platform:, person: author.person, followable: category, community:)
    blocked = joined_member
    BetterTogether::PersonBlock.create!(blocker: reader.person, blocked: blocked.person)

    publish('For two categories', community:, categories: [category, second])
    publish('Just for me', community:, privacy: 'private')
    publish('From someone blocked', community:, creator: blocked.person)

    expect(followed_notices(reader).map(&:title)).to eq(['New post: For two categories'])
    expect(followed_notices(author).map(&:title)).to eq(['New post: From someone blocked'])
    sign_in(reader)
    visit better_together.notifications_path(locale:)
    expect(page).to have_text('New post: For two categories')
    expect(page).to have_no_text('Just for me')
  end

  it 'AC-N17 removes follows with the account' do
    BetterTogether::Follow.create!(platform:, person: reader.person, followable: topic)

    follows = BetterTogether::Follow.where(person_id: reader.person.id)

    expect { BetterTogether::PersonDeletionAnonymizer.call(person: reader.person) }
      .to change(follows, :count).from(1).to(0)
  end

  it 'AC-X2 offers no follow control to a visitor who is not signed in', :aggregate_failures do
    open_topic = publish('Open to all', community:, privacy: 'public')

    visit better_together.post_path(open_topic, locale:)

    expect(page).to have_text('Open to all')
    expect(page).to have_no_css('.follow-toggle')
  end
end
