# frozen_string_literal: true

require 'rails_helper'

# AC-P11: a full export carries every publication record and plants once, silently; a web
# export carries only what the viewer may see.
RSpec.describe 'Publication seed types' do # rubocop:disable RSpec/DescribeClass
  let(:source) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }
  let(:target) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform') }
  let(:export_dir) { Dir.mktmpdir('seed-publications') }
  let(:community) { create(:better_together_community, platform: source, privacy: 'public') }
  let(:publication) { create(:better_together_publication, community:, identifier: 'field-notes') }
  let(:volume) { create(:better_together_publication_volume, publication:, number: 4, year: 2025) }
  let(:upload) do
    record = build(:better_together_upload, platform: source, privacy: 'public')
    record.file.attach(io: StringIO.new('issue body'), filename: 'issue.pdf', content_type: 'application/pdf')
    record.tap(&:save!)
  end
  let(:issue) { create(:better_together_publication_issue, volume:, number: 2, page_count: 40, upload:) }
  let(:draft) { create(:better_together_publication_issue, volume:, number: 3, published_at: nil) }
  let(:article) do
    create(:better_together_publication_article, issue:, identifier: 'spring-finds', start_page: 7, position: 1)
  end
  let(:writer) { create(:better_together_person, platform: source, privacy: 'public', identifier: 'ann-writer') }

  before do
    Current.platform = source
    draft
    BetterTogether::Authorship.create!(authorable: article, author: writer, role: 'author', pages: '7-9')
    BetterTogether::Authorship.create!(authorable: issue, author: writer, role: 'cover_artist')
  end

  after do
    Current.platform = nil
    FileUtils.remove_entry(export_dir)
  end

  def export(name = 'full', **)
    BetterTogether::Seeds::PlatformExport.call(platform: source, destination: File.join(export_dir, name), **)
  end

  def plant(path)
    BetterTogether::Seeds::Plant.call(path:, platform: target, apply: true)
  end

  def planted(model)
    model.where(platform_id: target.id)
  end

  it 'plants the whole chain with its file and credits, and a rerun adds nothing', :aggregate_failures do
    path = export.path

    expect(plant(path)[:errors]).to be_blank
    expect(plant(path)).to include(created: 0, skipped_edited: 0, errors: [])
    copy = planted(BetterTogether::PublicationArticle).sole
    expect([copy.identifier, copy.start_page, copy.position]).to eq(['spring-finds', 7, 1])
    expect([copy.issue.number, copy.issue.page_count, copy.issue.volume.number, copy.issue.volume.year])
      .to eq([2, 40, 4, 2025])
    expect(copy.publication.identifier).to eq('field-notes')
    expect(copy.issue.upload.file.download).to eq('issue body')
    expect(planted(BetterTogether::PublicationIssue).pluck(:number)).to contain_exactly(2, 3)
    expect(planted(BetterTogether::Authorship).map { |credit| [credit.role, credit.pages] })
      .to contain_exactly(%w[author 7-9], ['cover_artist', nil])
  end

  it 'credits nobody who was not credited and mails nobody', :aggregate_failures do
    path = export.path

    expect { plant(path) }.not_to(change { ActionMailer::Base.deliveries.size })
    expect(planted(BetterTogether::Publication).sole.contributions).to be_empty
  end

  it "keeps drafts out of a member's export and in a content manager's" do
    member = create(:better_together_user, :confirmed)
    organizer = create(:better_together_user, :confirmed)
    { member => 'community_member', organizer => 'community_organizer' }.each do |user, role|
      BetterTogether::PersonCommunityMembership.create!(
        joinable: community, member: user.person, status: 'active',
        role: BetterTogether::Role.find_default(role, platform: source)
      )
    end

    expect(export('member', viewer: member).counts[:publication_issue]).to eq(1)
    expect(export('organizer', viewer: organizer).counts[:publication_issue]).to eq(2)
  end

  it 'plants a page block pointing at the planted publication' do
    page = create(:better_together_page, platform: source, privacy: 'public', published_at: 1.day.ago)
    page.page_blocks.create!(block: create(:content_publication_issues_block, publication:, item_limit: 2))

    expect(plant(export.path)[:errors]).to be_blank

    block = planted(BetterTogether::Content::Block).where(type: 'BetterTogether::Content::PublicationIssuesBlock').sole
    expect(block.publication).to eq(planted(BetterTogether::Publication).sole)
    expect(block.item_limit.to_i).to eq(2)
  end

  it 'declares or explains every publication attribute' do
    carried_otherwise = %w[id lock_version created_at updated_at platform_id identifier community_id publication_id
                           publication_volume_id publication_issue_id upload_id]

    %i[publication publication_volume publication_issue publication_article].each do |type|
      definition = BetterTogether::Seeds::Registry.fetch(type)
      declared = (definition.writable_attributes + [definition.position_column]).compact.map(&:to_s)
      missing = definition.model.column_names - declared - carried_otherwise

      expect(missing).to be_empty, "#{type}: #{missing.join(', ')}"
    end
  end
end
