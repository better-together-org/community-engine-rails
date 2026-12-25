# frozen_string_literal: true

require 'rails_helper'

# What is planted shows on screen, and the API answers as the screens do.
RSpec.describe 'Portability and API parity', :js, :no_auth, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:password) { 'SecureTest123!@#' }
  let(:member) { create(:better_together_user, :confirmed, password:) }
  let(:locale) { I18n.default_locale }

  before { Current.platform = platform }

  after do
    Current.platform = Capybara.app_host = nil
  end

  def post_titled(title, on:, home:, privacy: 'public')
    author = create(:better_together_person, platform: on, privacy: 'public')
    create(:better_together_post, :published, platform: on, community: home, privacy:, title:,
                                              identifier: title.parameterize, creator: author, author:)
  end

  def reply_to(post, words)
    BetterTogether::Comment.create!(commentable: post, creator: post.creator, platform: post.platform, content: words)
  end

  it 'AC-X4 shows planted discussions once on the platform they were planted on', :aggregate_failures do
    source, target = Array.new(2) { hosted_platform }
    home = create(:better_together_community, privacy: 'public').tap { |c| c.update_columns(platform_id: source.id) }
    Current.set(platform: source) { reply_to(post_titled('Carried across', on: source, home:), 'And its reply') }

    carry(source, target)

    visit_on(target, better_together.post_path(planted_on(target), locale:))
    expect(page).to have_text('Carried across')
    expect(page).to have_text('And its reply', count: 1)
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  def hosted_platform
    create(:better_together_platform, type: 'BetterTogether::HostedPlatform', privacy: 'public',
                                      host_url: "http://club-#{SecureRandom.hex(4)}.localhost",
                                      requires_invitation: false)
  end

  # Chrome resolves *.localhost to this machine; the port belongs to the test server, not the platform.
  def visit_on(target, path)
    visit '/'
    port = URI(page.current_url).port
    Capybara.app_host = "#{target.host_url}:#{port}"
    visit path
  end

  def carry(source, target)
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'out')
      Current.set(platform: source) { BetterTogether::Seeds::PlatformExport.call(platform: source, destination: path) }
      reports = Array.new(2) { BetterTogether::Seeds::Plant.call(path:, platform: target, apply: true) }
      expect(reports.flat_map { |report| Array(report[:errors]) }).to be_empty
    end
  end

  def planted_on(target)
    BetterTogether::Post.where(platform_id: target.id, identifier: 'carried-across').sole
  end

  it 'AC-X5 refuses through the API what the screens refuse, and allows what they allow', :aggregate_failures do
    open_post = post_titled('Open to read', on: platform, home: community)
    closed_post = post_titled('Kept private', on: platform, home: community, privacy: 'private')
    reply_to(open_post, 'A reply anyone may read')
    reply_to(closed_post, 'A reply kept private')
    capybara_sign_in_user(member.email, password)

    visit better_together.post_path(open_post, locale:)
    expect(page).to have_text('A reply anyone may read')
    visit better_together.post_path(closed_post, locale:)
    expect(page).to have_no_text('A reply kept private')

    api = api_replies(open_post) + api_replies(closed_post)
    expect(api).to include('A reply anyone may read')
    expect(api).not_to include('A reply kept private')
  end

  def api_replies(post)
    session, token = api_session
    session.get '/api/v1/comments', params: { filter: { commentable_type: 'BetterTogether::Post', commentable_id: post.id } },
                                    headers: { 'Authorization' => token, 'Accept' => 'application/vnd.api+json' }
    session.response.body
  end

  def api_session
    session = ActionDispatch::Integration::Session.new(Rails.application)
    session.host! URI(BetterTogether::Platform.find_by!(host: true).host_url).host
    session.post '/api/auth/sign-in', params: { user: { email: member.email, password: } }, as: :json
    [session, session.response.headers['Authorization']]
  end
end
