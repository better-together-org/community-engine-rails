# frozen_string_literal: true

require 'rails_helper'

# Who may not read or change a discussion, tried in the browser.
RSpec.describe 'Forum boundaries', :js, :no_auth, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:password) { 'SecureTest123!@#' }
  let(:member) { create(:better_together_user, :confirmed, password:) }
  let(:locale) { I18n.default_locale }

  before { Current.platform = platform }
  after { Current.platform = nil }

  def post_on(home_platform, home, title, privacy: 'public')
    author = create(:better_together_person, platform: home_platform, privacy: 'public')
    create(:better_together_post, :published, platform: home_platform, community: home, privacy:, title:,
                                              creator: author, author:)
  end

  it 'AC-X2 refuses a member someone else’s private topic and its edit form', :aggregate_failures do
    private_post = post_on(platform, community, 'Kept between us', privacy: 'private')
    capybara_sign_in_user(member.email, password)

    [better_together.post_path(private_post, locale:), better_together.edit_post_path(private_post, locale:)].each do |path|
      visit path
      expect(page).to have_no_text('Kept between us')
      expect(page).to have_no_field('post[title_en]')
    end
  end

  it 'AC-X3 does not show a discussion that belongs to another platform', :aggregate_failures do
    other = create(:better_together_platform)
    home = create(:better_together_community, privacy: 'public').tap { |c| c.update_columns(platform_id: other.id) }
    elsewhere = Current.set(platform: other) { post_on(other, home, 'From another place') }
    capybara_sign_in_user(member.email, password)

    visit better_together.posts_path(locale:)
    expect(page).to have_no_text('From another place')
    visit better_together.post_path(elsewhere, locale:)
    expect(page).to have_no_text('From another place')
  end
end
