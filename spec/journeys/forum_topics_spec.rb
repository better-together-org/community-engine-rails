# frozen_string_literal: true

require 'rails_helper'

# Stakeholder journeys for the forum topics view: every view is reached by clicking from the home page.
RSpec.describe 'Forum topics journeys', :journey, :js, :no_auth do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let(:password) { 'SecureTest123!@#' }
  let(:community) { platform.primary_community }
  let(:replier) { person('Theo Neighbour', member: true) }
  let(:gardens) { create(:category, platform:, name: 'Gardens', color: '#1f6f43') }
  let!(:older) { topic('Seed swap', published_at: 3.days.ago) }
  let!(:newer) { topic('Tool library', published_at: 1.day.ago) }
  let(:route_sets) { [BetterTogether::Engine.routes, Rails.application.routes] }
  let!(:saved_route_defaults) { route_sets.map(&:default_url_options) }

  # Longer than the default so a busy CI host does not read as a missing control.
  around { |example| Capybara.using_wait_time(10) { example.run } }

  before do
    Current.platform = platform
    # Header links are absolute URLs; point them at the test server so a click stays on it.
    server = { host: Capybara.server_host, port: Capybara.current_session.server.port }
    route_sets.each { |routes| routes.default_url_options = routes.default_url_options.merge(server) }
    switch_forum_views('stable')
    older.categories << gardens
    create(:comment, commentable: older, creator: replier.person, platform:, content: 'I have tomatoes',
                     created_at: 1.hour.ago)
  end

  after do
    route_sets.zip(saved_route_defaults).each { |routes, options| routes.default_url_options = options }
    switch_forum_views('off')
    Current.platform = nil
  end

  def switch_forum_views(rollout)
    platform.update!(feature_gate_rollouts: platform.feature_gate_rollouts.to_h.merge('forum_views' => rollout))
  end

  def topic(title, home: community, **)
    create(:better_together_post, title:, platform:, community: home, privacy: 'public', **)
  end

  def person(name, member: false)
    create(:better_together_user, :confirmed, password:).tap do |user|
      user.person.update!(name:)
      grant_content_publishing_agreement(user.person)
      next unless member

      create(:better_together_person_community_membership, joinable: community, member: user.person, status: 'active',
                                                           role: BetterTogether::Role.find_default('community_member',
                                                                                                   platform:))
    end
  end

  def t(key, **)
    I18n.t("better_together.#{key}", **)
  end

  def row(post)
    "##{ActionView::RecordIdentifier.dom_id(post, :topic)}"
  end

  def titles
    all('#topics-list .topic-title').map(&:text)
  end

  def go_home
    visit better_together.home_page_path(locale:)
  end

  def sign_in(user)
    go_home
    click_link t('navbar.sign_in', default: 'Sign In'), match: :first
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: password
    click_button 'Sign In'
    expect(page).to have_css('#user-nav .identity-name', text: user.person.name)
  end

  def open_posts
    within('#header-nav') { click_link 'Posts' }
    expect(page).to have_css('#posts-search-submit', visible: :all)
  end

  def choose_topics_view
    click_button t('view_switcher.change_view')
    click_button t('view_switcher.button_label', view: t('view_switcher.types.topics'))
    expect(page).to have_css('#topics-list')
  end

  def expect_accessible
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  def press(key)
    page.driver.browser.action.send_keys(key).perform
  end

  # Tabs until the control has focus, then requires a visible focus indicator on it.
  def tab_to(selector)
    reached = 150.times.any? do
      press(:tab)
      page.evaluate_script("document.activeElement.matches(#{selector.to_json})")
    end
    expect(reached).to be(true), "#{selector} is not reachable with Tab"
    indicator = page.evaluate_script(<<~JS)
      (function(s) { return (s.outlineStyle !== 'none' && parseFloat(s.outlineWidth) > 0) || s.boxShadow !== 'none'
        || s.textDecorationLine.includes('underline'); })(getComputedStyle(document.activeElement))
    JS
    expect(indicator).to be(true), "#{selector} has no visible focus indicator"
  end

  it 'AC-F1 AC-X1 member reads the topics list, opens a topic and returns, by keyboard alone', :aggregate_failures do
    sign_in(person('Mara Member', member: true))
    go_home

    tab_to('#header-nav a[href$="/posts"]')
    press(:enter)
    expect(page).to have_css('#posts-search-submit', visible: :all)
    tab_to("[aria-label=\"#{t('view_switcher.label')}\"] > button")
    press(:enter)
    tab_to("button[aria-label=\"#{t('view_switcher.switch_to', view: t('view_switcher.types.topics'))}\"]")
    press(:enter)

    within(row(older)) do
      expect(page).to have_css('.topic-categories', text: 'Gardens')
      expect(page).to have_css('.topic-posters', text: 'Theo Neighbour')
      expect(page).to have_css('.topic-replies', text: '1 reply')
      expect(page).to have_css('.topic-last-activity time')
    end
    expect_accessible

    tab_to("#{row(older)} a.topic-title")
    press(:enter)
    expect(page).to have_css('h1', text: 'Seed swap')
    expect(page).to have_text('I have tomatoes')
    expect_accessible

    tab_to('.resource-toolbar a[href$="/posts"]')
    press(:enter)
    expect(page).to have_css('#topics-list')
  end

  it 'AC-F2 AC-F3 member sees pins first in a community, filters by category and clears it', :aggregate_failures do
    newer.update!(pinned_at: Time.current)
    elsewhere = topic('Harbour garden day', home: create(:better_together_community, platform:, privacy: 'public'))
    elsewhere.categories << gardens
    sign_in(person('Mara Member', member: true))

    find('#userNavbarDropdownMenuLink').click
    within('#user-nav') { click_link community.name }
    find('#communityTabs [role="tab"]', text: /Posts/).click
    within('#community-posts') { choose_topics_view }
    expect(titles).to eq(['Tool library', 'Seed swap'])
    expect(page).to have_css("#{row(newer)} .topic-pinned")
    expect_accessible

    find('#posts-filter-toggle').click
    find('#posts-filter-sidebar .ss-main', match: :first).click
    find('.ss-option', text: 'Gardens').click
    find('#posts-search-submit').click
    expect(page).to have_no_css(row(newer))
    expect(titles).to eq(['Seed swap'])
    expect_accessible

    find('#posts-filter-toggle').click
    find('#posts-clear-filters').click
    expect(page).to have_css(row(newer))
    expect(titles).to eq(['Tool library', 'Seed swap'])
  end

  it 'AC-F4 outsider gets no count, order, name or text of members-only replies', :aggregate_failures do
    create(:comment_config, commentable: older, visibility: 'community')
    sign_in(person('Olive Outsider'))

    open_posts
    choose_topics_view
    expect(titles).to eq(['Tool library', 'Seed swap'])
    expect(page).to have_css("#{row(older)} .topic-replies", text: '0 replies')
    expect(page).to have_no_text('Theo Neighbour')
    expect_accessible

    click_link 'Seed swap'
    expect(page).to have_css('h1', text: 'Seed swap')
    expect(page).to have_no_text('I have tomatoes')
    expect(page).to have_no_text('Theo Neighbour')
    expect_accessible
  end

  # The Posts link is for signed-in people only, so a visitor is offered no way into the list or its topics.
  it 'AC-F5 signed-out visitor is offered no way into topics and sees no reply, count or name', :aggregate_failures do
    create(:comment_config, commentable: older, visibility: 'community')
    go_home

    expect(page).to have_link(t('navbar.sign_in', default: 'Sign In'))
    expect(page).to have_no_css('#header-nav a[href$="/posts"]', visible: :all)
    expect(page).to have_no_css('#topics-list', visible: :all)
    ['Seed swap', 'Tool library', 'Theo Neighbour', 'I have tomatoes', '1 reply'].each do |hidden|
      expect(page).to have_no_text(hidden)
    end
    expect_accessible
  end
end
