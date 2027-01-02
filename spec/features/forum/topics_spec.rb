# frozen_string_literal: true

require 'rails_helper'

# Stakeholder criteria AC-F1 to AC-F5: browsing discussions as topics.
# :no_auth stops the spec helpers signing in a default account over the one each example chooses.
RSpec.describe 'Forum topics', :js, :no_auth, :skip_host_setup, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let(:community) { create(:better_together_community, platform:, privacy: 'public', name: 'Harbour') }
  let(:user) { create(:better_together_user, :confirmed, password: 'SecureTest123!@#') }
  let(:category) { create(:category, platform:, name: 'Gardens', color: '#1f6f43') }
  let!(:older) { topic('Seed swap', published_at: 3.days.ago) }
  let!(:newer) { topic('Tool library', published_at: 1.day.ago) }

  before do
    Current.platform = platform
    platform.update!(feature_gate_rollouts: { 'forum_views' => 'stable' })
    create(:better_together_person_community_membership, joinable: community, member: user.person, status: 'active')
    older.categories << category
    create(:comment, commentable: older, creator: user.person, platform:, content: 'I have tomatoes',
                     created_at: 1.hour.ago)
  end

  after { Current.platform = nil }

  def topic(title, **attributes)
    create(:better_together_post, title:, platform:, community:, privacy: 'public', **attributes)
  end

  def open_topics(params = {})
    capybara_sign_in_user(user.email, 'SecureTest123!@#')
    visit better_together.posts_path(locale:, community_id: community.slug, **params)
    switch_to_topics
  end

  def switch_to_topics
    click_button I18n.t('better_together.view_switcher.change_view')
    click_button I18n.t('better_together.view_switcher.button_label',
                        view: I18n.t('better_together.view_switcher.types.topics'))
    expect(page).to have_css('#topics-list')
  end

  def titles
    all('#topics-list .topic-title').map(&:text)
  end

  it 'AC-F1 shows each topic with its categories, posters, replies and last activity', :aggregate_failures do
    open_topics

    within("##{ActionView::RecordIdentifier.dom_id(older, :topic)}") do
      expect(page).to have_link('Seed swap')
      expect(page).to have_css('.topic-categories', text: 'Gardens')
      expect(page).to have_css('.topic-posters', text: user.person.name)
      expect(page).to have_css('.topic-replies', text: '1 reply')
      expect(page).to have_css('.topic-last-activity time')
    end
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  it 'AC-F2 lists pinned topics first, then the latest activity', :aggregate_failures do
    open_topics
    expect(titles).to eq(['Seed swap', 'Tool library'])

    newer.update!(pinned_at: Time.current)
    visit current_url

    expect(titles).to eq(['Tool library', 'Seed swap'])
  end

  it 'AC-F3 filters by category inside the community only' do
    elsewhere = create(:better_together_post, title: 'Other harbour', platform:, privacy: 'public',
                                              community: create(:better_together_community, platform:, privacy: 'public'))
    elsewhere.categories << category

    open_topics(category_ids: [category.id])

    expect(titles).to eq(['Seed swap'])
  end

  it 'AC-F4 gives no sign of replies meant for members only', :aggregate_failures do
    create(:comment_config, commentable: older, visibility: 'community')
    BetterTogether::PersonCommunityMembership.where(joinable: community, member: user.person).destroy_all

    open_topics

    expect(titles).to eq(['Tool library', 'Seed swap'])
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(older, :topic)} .topic-replies", text: '0 replies')
  end

  describe 'AC-F5' do
    it 'offers no topics view while the gate is off' do
      platform.update!(feature_gate_rollouts: { 'forum_views' => 'off' })
      capybara_sign_in_user(user.email, 'SecureTest123!@#')
      visit better_together.posts_path(locale:)
      click_button I18n.t('better_together.view_switcher.change_view')

      expect(page).to have_no_button(I18n.t('better_together.view_switcher.button_label',
                                            view: I18n.t('better_together.view_switcher.types.topics')))
    end

    it 'never shows topics to a signed-out visitor' do
      visit better_together.posts_path(locale:)

      expect(page).to have_no_css('#topics-list')
    end
  end

  it 'AC-F9 starts a topic that arrives ready and lands at the top', :aggregate_failures do
    grant_content_publishing_agreement(user.person)
    open_topics(category_ids: [category.id])
    find('#start-topic-btn').send_keys(:return)

    expect(page).to have_select('post[privacy]', selected: I18n.t('attributes.privacy_list.community'))
    expect(find_field('post[published_at]').value).to be_present
    expect(page).to have_css("select[name='post[category_ids][]'] option[selected][value='#{category.id}']",
                             visible: :all)

    fill_in "post[title_#{locale}]", with: 'Rain barrels'
    find("trix-editor[input*='content_#{locale}']", visible: true).set('Who has one to spare?')
    click_button I18n.t('better_together.posts.save_post', default: 'Save Post'), match: :first
    # The redirect leaves the test server's origin (the platform answers to www.example.com), so wait on the record.
    Timeout.timeout(10) { sleep 0.2 until BetterTogether::Post.where(community:).count == 3 }
    visit better_together.posts_path(locale:, community_id: community.slug)
    expect(titles).to eq(['Rain barrels', 'Seed swap', 'Tool library'])
  end

  it 'offers no order choice, and prompts for the publishing agreement', :aggregate_failures do
    BetterTogether::Agreement.find_or_create_by!(identifier: BetterTogether::PublicVisibilityGate::AGREEMENT_IDENTIFIER)
    open_topics

    expect(page).to have_no_css('#posts-order-by', visible: :all)
    expect(page).to have_no_css('#start-topic-btn')
    expect(page).to have_css('.agreement-modal-link')
  end

  it 'AC-X1 fits a phone without sideways scrolling' do
    open_topics
    size = page.current_window.size
    page.current_window.resize_to(360, 800)

    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
  ensure
    # The browser is shared, so a phone-sized window would leak into later specs.
    page.current_window.resize_to(*size) if size
  end
end
