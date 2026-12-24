# frozen_string_literal: true

require 'rails_helper'

# AC-P6 and AC-P10: managing belongs to the community's content managers; drafts and private
# records elsewhere are closed to platform managers; nothing crosses platforms.
RSpec.describe BetterTogether::PublicationPolicy do
  let(:host) { BetterTogether::Platform.find_by(host: true) }
  let(:community) { create(:better_together_community, privacy: 'public') }
  let(:publication) { create(:better_together_publication, community:) }
  let(:volume) { create(:better_together_publication_volume, publication:) }
  let(:issue) { create(:better_together_publication_issue, volume:) }
  let(:draft) { create(:better_together_publication_issue, volume:, published_at: nil) }
  let(:private_issue) { create(:better_together_publication_issue, volume:, privacy: 'private') }
  let(:article) { create(:better_together_publication_article, issue:) }
  let(:draft_article) { create(:better_together_publication_article, issue: draft) }
  let(:organizer) { create(:better_together_user, :confirmed) }
  let(:member) { create(:better_together_user, :confirmed) }
  let(:manager) { create(:better_together_user, :confirmed, :platform_manager) }

  before do
    configure_host_platform
    Current.platform = host
    { organizer => 'community_organizer', member => 'community_member' }.each do |user, role|
      BetterTogether::PersonCommunityMembership.create!(
        joinable: community, member: user.person, status: 'active',
        role: BetterTogether::Role.find_default(role, platform: host)
      )
    end
  end

  after { Current.platform = nil }

  def allowed?(user, record, action)
    Pundit::PolicyFinder.new(record).policy!.new(user, record).public_send("#{action}?")
  end

  def listed(user, model)
    "#{model.name}Policy::Scope".constantize.new(user, model).resolve.pluck(:id)
  end

  it 'lets anyone read what is published, down to the article' do
    [publication, volume, issue, article].each do |record|
      expect(allowed?(nil, record, :show)).to be(true), record.class.name
    end
    expect(listed(nil, BetterTogether::PublicationArticle)).to include(article.id)
  end

  it 'hides drafts and private issues from members and signed-out readers' do
    draft_article
    [nil, member].each do |user|
      [draft, private_issue, draft_article].each { |record| expect(allowed?(user, record, :show)).to be(false) }
      expect(listed(user, BetterTogether::PublicationIssue)).not_to include(draft.id, private_issue.id)
      expect(listed(user, BetterTogether::PublicationArticle)).not_to include(draft_article.id)
    end
  end

  it 'does not show a child of a publication the reader may not see' do
    issue
    publication.update!(privacy: 'private')

    [volume, issue].each { |record| expect(allowed?(member, record, :show)).to be(false) }
    expect(listed(member, BetterTogether::PublicationIssue)).not_to include(issue.id)
  end

  it "lets the community's content managers manage and list everything in it" do
    [publication, volume, issue, draft, private_issue].each do |record|
      expect(allowed?(organizer, record, :show)).to be(true)
      expect(allowed?(organizer, record, :update)).to be(true)
      expect(allowed?(organizer, record, :destroy)).to be(true)
    end
    expect(listed(organizer, BetterTogether::PublicationIssue)).to include(draft.id, private_issue.id)
  end

  it 'refuses changes by members and signed-out readers (AC-P6)' do
    [nil, member].each do |user|
      [publication, volume, issue, article].each do |record|
        expect(allowed?(user, record, :update)).to be(false)
        expect(allowed?(user, record, :destroy)).to be(false)
      end
      expect(allowed?(user, BetterTogether::PublicationIssue.new(volume:), :create)).to be(false)
    end
  end

  it "does not open another community's drafts to a platform manager" do
    [draft, private_issue].each do |record|
      expect(allowed?(manager, record, :show)).to be(false)
      expect(allowed?(manager, record, :update)).to be(false)
    end
    expect(allowed?(manager, issue, :update)).to be(true)
    expect(listed(manager, BetterTogether::PublicationIssue)).not_to include(draft.id, private_issue.id)
  end

  it "lets a platform manager manage the platform's own drafts" do
    own = create(:better_together_publication, community: host.community, published_at: nil)

    expect(allowed?(manager, own, :update)).to be(true)
    expect(listed(manager, BetterTogether::Publication)).to include(own.id)
  end

  it 'closes records of another platform to reading and changing (AC-P10)' do
    other = create(:better_together_platform)
    elsewhere = create(:better_together_publication, platform: nil,
                                                     community: create(:better_together_community, platform: other,
                                                                                                   privacy: 'public'))

    [nil, organizer, manager].each do |user|
      expect(allowed?(user, elsewhere, :show)).to be(false)
      expect(allowed?(user, elsewhere, :update)).to be(false)
      expect(listed(user, BetterTogether::Publication)).not_to include(elsewhere.id)
    end
  end

  it "gives someone who manages another platform's community nothing there through this one (AC-P10)" do
    other = create(:better_together_platform)
    other_community = create(:better_together_community, platform: other, privacy: 'public')
    BetterTogether::PersonCommunityMembership.create!(
      joinable: other_community, member: organizer.person, status: 'active',
      role: BetterTogether::Role.find_default('community_organizer', platform: other)
    )
    elsewhere = create(:better_together_publication, platform: nil, community: other_community, published_at: nil)

    expect(allowed?(organizer, elsewhere, :show)).to be(false)
    expect(allowed?(organizer, BetterTogether::PublicationVolume.new(publication: elsewhere), :create)).to be(false)
  end

  it "lists a private community's public records for its members" do
    issue
    community.update!(privacy: 'community')

    expect(listed(member, BetterTogether::Publication)).to include(publication.id)
    expect(listed(member, BetterTogether::PublicationIssue)).to include(issue.id)
    expect(listed(nil, BetterTogether::PublicationIssue)).not_to include(issue.id)
  end

  it "does not create a publication for another platform's community through this one (AC-P10)" do
    other = create(:better_together_platform)
    other_community = create(:better_together_community, platform: other)
    BetterTogether::PersonCommunityMembership.create!(
      joinable: other_community, member: organizer.person, status: 'active',
      role: BetterTogether::Role.find_default('community_organizer', platform: other)
    )

    expect(allowed?(organizer, BetterTogether::Publication.new(community: other_community), :create)).to be(false)
    claimed_here = BetterTogether::Publication.new(community: other_community, platform: host)
    expect(allowed?(organizer, claimed_here, :create)).to be(false)
  end

  it 'does not let a platform manager create in another community by marking the record published' do
    published = { privacy: 'public', published_at: Time.current }

    expect(allowed?(manager, BetterTogether::Publication.new(community:, **published), :create)).to be(false)
    expect(allowed?(manager, BetterTogether::PublicationIssue.new(volume:, **published), :create)).to be(false)
    unsaved = BetterTogether::Publication.new(community:, **published)
    expect(allowed?(manager, BetterTogether::PublicationVolume.new(publication: unsaved), :create)).to be(false)
  end

  it 'lets an organizer open a blank publication before choosing its community' do
    expect(allowed?(organizer, BetterTogether::Publication.new, :new)).to be(true)
    expect(allowed?(member, BetterTogether::Publication.new, :new)).to be(false)
  end
end
