# frozen_string_literal: true

require 'rails_helper'

# Categories, posts, replies and reply settings survive an export and planting on another platform.
RSpec.describe BetterTogether::Seeds::PlatformExport, :no_auth do
  include ActiveJob::TestHelper

  let(:source) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }
  let(:target) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }
  # Not the platform's editorial community, where managers also see private posts.
  let(:community) do
    create(:better_together_community, privacy: 'public').tap { |c| c.update_columns(platform_id: source.id) }
  end
  let(:author) { create(:better_together_person, platform: source, privacy: 'public') }
  let(:category) do
    create(:category, platform: source, color: '#0072B2', name: 'Announcements')
  end
  let!(:open_post) { discussion('public', 'Open topic') }
  let!(:hidden_post) { discussion('private', 'Private topic') }
  let(:export_dir) { Dir.mktmpdir('seed-discussions') }
  let(:export_path) { File.join(export_dir, 'out') }
  let(:manager) do
    create(:better_together_user, :confirmed).tap do |user|
      role = BetterTogether::Role.find_default('platform_steward', platform: source)
      source.person_platform_memberships.create!(member: user.person, role:, status: 'active')
      member_role = BetterTogether::Role.find_default('community_member', platform: source)
      community.person_community_memberships.create!(member: user.person, role: member_role, status: 'active')
    end
  end

  after { FileUtils.remove_entry(export_dir) }

  def discussion(privacy, title) # rubocop:disable Metrics/AbcSize
    post = create(:better_together_post, platform: source, community:, author:, creator_id: author.id,
                                         title:, identifier: title.parameterize, published_at: 1.day.ago)
    post.update_columns(privacy:)
    Current.set(platform: source) { post.categories << category }
    post.create_comment_config!(permission: 'community')
    BetterTogether::Comment.create!(commentable: post, creator: author, platform: source, content: "Reply to #{title}")
    post
  end

  def export(viewer: nil)
    Current.set(platform: source) { described_class.call(platform: source, destination: export_path, viewer:) }
  end

  def plant
    BetterTogether::Seeds::Plant.call(path: export_path, platform: target, apply: true)
  end

  def planted(model)
    model.where(platform_id: target.id)
  end

  it 'gives reply settings the platform of their post' do
    expect(open_post.comment_config.platform_id).to eq(source.id)
  end

  it 'writes everything, private posts included, in the full export', :aggregate_failures do
    result = export

    expect(result.counts).to include(category: 1, post: 2, categorization: 2, comment: 2, comment_config: 2)
  end

  it 'plants discussions once, however often the packet is planted', :aggregate_failures do
    export
    reports = [plant, plant]

    expect(reports.flat_map { |r| Array(r[:errors]) }).to be_empty
    expect(planted(BetterTogether::Post).count).to eq(2)
    expect(planted(BetterTogether::Comment).count).to eq(2)
    expect(planted(BetterTogether::CommentConfig).pluck(:permission)).to eq(%w[community community])
    expect(planted(BetterTogether::Categorization).count).to eq(2)
    post = planted(BetterTogether::Post).find_by!(identifier: 'open-topic')
    expect(post.categories.map(&:color)).to eq(['#0072B2'])
    expect(post.comments.map(&:content)).to eq(['Reply to Open topic'])
  end

  it 'keeps each community’s choice about the same category apart', :aggregate_failures do
    second = create(:better_together_community, privacy: 'public').tap { |c| c.update_columns(platform_id: source.id) }
    { community => 'following', second => 'muted' }.each do |home, state|
      BetterTogether::Follow.create!(platform: source, person: author, followable: category, community: home, state:)
    end
    BetterTogether::Follow.watch!(author, open_post).update!(state: 'muted')
    watched = BetterTogether::Follow.where(platform_id: source.id).count

    export
    reports = [plant, plant]

    expect(reports.flat_map { |r| Array(r[:errors]) }).to be_empty
    expect(planted(BetterTogether::Follow).count).to eq(watched)
    in_category = planted(BetterTogether::Follow).where(followable_type: 'BetterTogether::Category')
    expect(in_category.map(&:state)).to contain_exactly('following', 'muted')
  end

  it 'replants a nested formatted thread as unchanged', :aggregate_failures do
    base = open_post.comments.sole
    answer = BetterTogether::Comment.create!(commentable: open_post, creator: author, platform: source,
                                             reply_to: base, rich_content: '<div><strong>Bold</strong> answer</div>')
    BetterTogether::Comment.create!(commentable: open_post, creator: author, platform: source, reply_to: answer,
                                    content: 'Deeper')

    export
    reports = [plant, plant]

    expect(reports.flat_map { |r| Array(r[:errors]) }).to be_empty
    copies = planted(BetterTogether::Comment).where(content: ['Bold answer', 'Deeper']).index_by(&:content)
    expect(copies['Deeper'].reply_to).to eq(copies['Bold answer'])
    expect(copies['Bold answer'].rich_content.body.to_html).to include('<strong>Bold</strong>')
    expect(reports.last.values_at(:updated, :skipped_edited)).to eq([0, 0])
  end

  it 'leaves another platform’s discussions out' do
    other = create(:better_together_platform, type: 'BetterTogether::HostedPlatform')
    other_post = create(:better_together_post, platform: other, author:, creator_id: author.id, title: 'Elsewhere')
    BetterTogether::Comment.create!(commentable: other_post, creator: author, platform: other, content: 'Elsewhere reply')

    expect(export.counts).to include(post: 2, comment: 2)
  end

  def written
    Dir.glob(File.join(export_path, 'records/*.yml')).map { |f| File.read(f) }.join
  end

  def page_with_block(title, community:, privacy:)
    page = create(:better_together_page, platform: source, community:, privacy:, title:, identifier: title.parameterize)
    block = BetterTogether::Content::Markdown.create!(markdown_source: "#{title} body", privacy: 'public')
    block.update_columns(platform_id: source.id)
    page.page_blocks.create!(block:, position: 1)
    page
  end

  it 'leaves out the blocks and communities a manager cannot see', :aggregate_failures do
    closed = create(:better_together_community, privacy: 'private').tap { |c| c.update_columns(platform_id: source.id) }
    page_with_block('Closed room', community: closed, privacy: 'community')
    page_with_block('Open room', community:, privacy: 'public')

    result = export(viewer: manager)

    expect(written).to include('Open room body')
    expect(written).not_to include('Closed room')
    expect(result.warnings.join).to include('left out')
  end

  it 'keeps the platform’s own community for a manager who is not a member of it' do
    source.primary_community.update_columns(platform_id: source.id, privacy: 'private')
    outsider = create(:better_together_user, :confirmed).tap do |user|
      role = BetterTogether::Role.find_default('platform_steward', platform: source)
      source.person_platform_memberships.create!(member: user.person, role:, status: 'active')
    end

    export(viewer: outsider)

    expect(YAML.load_file(File.join(export_path, 'records/community.yml'))['records']).not_to be_empty
  end

  it 'leaves no navigation item pointing at one left out' do
    closed = create(:better_together_community, privacy: 'private').tap { |c| c.update_columns(platform_id: source.id) }
    hidden = page_with_block('Hidden target', community: closed, privacy: 'community')
    area = create(:better_together_navigation_area, platform: source)
    parent = create(:better_together_navigation_item, navigation_area: area, platform: source, linkable: hidden.reload)
    create(:better_together_navigation_item, navigation_area: area, platform: source, parent:)

    export(viewer: manager)

    expect(Array(plant[:errors])).to be_empty
  end

  it 'keeps categories of different types that share an identifier', :aggregate_failures do
    BetterTogether::Joatu::Category.create!(platform: source, identifier: 'other', name: 'Other exchange')
    create(:event_category, platform: source, identifier: 'other', name: 'Other events')
    export

    expect(Array(plant[:errors])).to be_empty
    expect(planted(BetterTogether::Category).where(identifier: 'other').count).to eq(2)
  end

  it 'sends nothing when planting' do
    export
    ActionMailer::Base.deliveries.clear

    expect { perform_enqueued_jobs { plant } }.not_to change(Noticed::Notification, :count)
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it 'limits the web export to what the manager may view', :aggregate_failures do
    result = export(viewer: manager)

    expect(result.counts).to include(post: 1, comment: 1, comment_config: 1, categorization: 1)
    written = Dir.glob(File.join(export_path, 'records/*.yml')).map { |f| File.read(f) }.join
    expect(written).to include('Open topic')
    expect(written).not_to include('Private topic')
    expect(plant[:errors]).to be_blank
  end
end
