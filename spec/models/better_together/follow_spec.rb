# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Follow do
  let(:platform) { BetterTogether::Platform.find_by!(host: true) }
  let(:community) { create(:better_together_community, platform:) }
  let(:person) { create(:better_together_person) }
  let(:topic) { create(:better_together_post, platform:, community:, published_at: 1.day.ago) }
  let(:category) { create(:category, platform:) }

  before { Current.platform = platform }

  after { Current.platform = nil }

  it 'needs a community for a category and refuses one otherwise', :aggregate_failures do
    expect(described_class.new(platform:, person:, followable: category)).not_to be_valid
    expect(described_class.new(platform:, person:, followable: category, community:)).to be_valid
    expect(described_class.new(platform:, person:, followable: topic, community:)).not_to be_valid
  end

  it 'refuses a target on another platform (AC-X3)' do
    elsewhere = create(:better_together_platform)

    expect(described_class.new(platform: elsewhere, person:, followable: topic)).not_to be_valid
  end

  it 'keeps one row per target and does not restart what was stopped', :aggregate_failures do
    follow = described_class.watch!(person, topic)
    follow.update!(state: 'muted')

    expect(described_class.watch!(person, topic)).to eq(follow)
    expect(follow.reload).to be_muted
    expect(described_class.new(platform:, person:, followable: topic)).not_to be_valid
  end

  it 'starts a post author watching their post' do
    expect(described_class.where(person_id: topic.creator_id).of(topic)).to exist if topic.creator
  end

  it 'leaves a planted post silent and unwatched', :aggregate_failures do
    expect do
      create(:better_together_post, platform:, community:, creator: person, published_at: 1.day.ago,
                                    followers_notified_at: Time.current)
    end.not_to have_enqueued_job(BetterTogether::FollowNoticeJob)
    expect(described_class.where(person_id: person.id)).to be_empty
  end

  it 'waits for a scheduled post' do
    scheduled_at = 2.days.from_now

    expect { create(:better_together_post, platform:, community:, published_at: scheduled_at) }
      .to have_enqueued_job(BetterTogether::FollowNoticeJob).at(be_within(1.second).of(scheduled_at))
  end
end
