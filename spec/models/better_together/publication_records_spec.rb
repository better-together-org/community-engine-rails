# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Publication do
  let(:host_platform) { BetterTogether::Platform.find_by(host: true) || configure_host_platform }
  let(:other_platform) { create(:better_together_platform) }
  let(:article) { create(:better_together_publication_article) }
  let(:issue) { article.issue }
  let(:publication) { issue.publication }

  before { configure_host_platform }

  it 'keeps the whole chain on one platform (AC-P10)' do
    records = [publication, issue.volume, issue, article]

    expect(records.map(&:platform_id).uniq).to eq([host_platform.id])
  end

  it "takes the parent's platform, not the request's (AC-P10)" do
    remote = create(:better_together_publication, community: create(:better_together_community, platform: other_platform),
                                                  platform: nil)
    volume = create(:better_together_publication_volume, publication: remote)

    expect([remote.platform_id, volume.platform_id]).to eq([other_platform.id, other_platform.id])
  end

  it 'refuses a child or file from another platform (AC-P10)' do
    volume = build(:better_together_publication_volume, publication:, platform: other_platform)
    issue.upload = create(:better_together_upload, platform: other_platform)

    expect(volume).not_to be_valid
    expect(volume.errors[:publication]).to be_present
    expect(issue).not_to be_valid
    expect(issue.errors[:upload]).to be_present
  end

  it 'numbers volumes and issues once within their parent' do
    volume = build(:better_together_publication_volume, publication:, number: issue.volume.number)
    again = build(:better_together_publication_issue, volume: issue.volume, number: issue.number)

    expect(volume).not_to be_valid
    expect(again).not_to be_valid
  end

  it 'allows the same identifier on another platform only' do
    same = build(:better_together_publication, identifier: publication.identifier)
    elsewhere = build(:better_together_publication, identifier: publication.identifier, platform: nil,
                                                    community: create(:better_together_community, platform: other_platform))

    expect(same).not_to be_valid
    expect(elsewhere).to be_valid
  end

  it 'offers each record its own credit roles and credits nobody automatically (AC-P7, AC-P9)' do
    expect(described_class.contribution_roles).to eq(%w[editor])
    expect(issue.class.contribution_roles).to eq(%w[editor photographer artist cover_artist])
    expect(article.class.contribution_roles).to eq(%w[author translator photographer artist])
    expect([publication, issue, article].flat_map { |record| record.contributions.to_a }).to be_empty
  end

  it 'removes volumes, issues and articles with the publication' do
    article

    expect { publication.destroy }.to change(BetterTogether::PublicationArticle, :count).by(-1)
                                                                                        .and change(BetterTogether::PublicationIssue,
                                                                                                    :count).by(-1)
  end

  it 'does not let a record move to another publication or community' do
    elsewhere = create(:better_together_publication_volume)

    expect(issue.update(volume: elsewhere)).to be(false)
    expect(issue.errors[:volume]).to be_present
    expect(article.reload.update(issue: create(:better_together_publication_issue))).to be(false)
    expect(publication.reload.update(community: create(:better_together_community))).to be(false)
  end

  it 'lets an issue move between volumes of its own publication' do
    other = create(:better_together_publication_volume, publication:)

    expect(issue.update(volume: other)).to be(true)
  end

  it 'keeps a community that still publishes from being deleted' do
    community = publication.community

    expect(community.destroy).to be(false)
    expect(described_class.where(id: publication.id)).to exist
  end
end
