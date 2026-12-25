# frozen_string_literal: true

require 'rails_helper'

# A person is told about, or shown, a match only when they could open the other record themselves.
RSpec.describe 'Joatu match visibility' do # rubocop:disable RSpec/DescribeClass
  include ActiveJob::TestHelper

  let(:offer_person) { create(:user, :confirmed).person }
  let(:request_person) { create(:user, :confirmed).person }
  let(:category) { create(:better_together_joatu_category) }

  def offer(privacy)
    create(:better_together_joatu_offer, creator: offer_person, privacy:, categories: [category])
  end

  def request(privacy)
    create(:better_together_joatu_request, creator: request_person, privacy:, categories: [category])
  end

  def match_notices_for(person)
    person.notifications.reload.select { |n| n.event.is_a?(BetterTogether::Joatu::MatchNotifier) }
  end

  describe 'notifications' do
    it 'tells only the owner of a private request about a community offer' do
      perform_enqueued_jobs do
        request('private')
        offer('community')
      end

      expect(match_notices_for(request_person).size).to eq(1)
      expect(match_notices_for(offer_person)).to be_empty
    end

    it 'tells only the owner of a private offer about a community request' do
      perform_enqueued_jobs do
        offer('private')
        request('community')
      end

      expect(match_notices_for(offer_person).size).to eq(1)
      expect(match_notices_for(request_person)).to be_empty
    end

    it 'tells nobody when both are private' do
      perform_enqueued_jobs do
        request('private')
        offer('private')
      end

      expect(match_notices_for(offer_person) + match_notices_for(request_person)).to be_empty
    end

    it 'tells both when both are community level' do
      perform_enqueued_jobs do
        request('community')
        offer('community')
      end

      expect(match_notices_for(offer_person).size).to eq(1)
      expect(match_notices_for(request_person).size).to eq(1)
    end

    it 'never emails a private request name to the other person' do
      private_request = nil
      perform_enqueued_jobs do
        private_request = request('private')
        offer('community')
      end

      mail_to_offerer = ActionMailer::Base.deliveries.select { |m| m.to.include?(offer_person.email) }
      mail_to_offerer.each { |mail| expect_no_mail_html_content(mail, private_request.name) }
    end
  end

  describe 'membership requests' do
    # A signed-in applicant: rows without a creator are already dropped by the SQL inequality.
    let(:membership) do
      create(:better_together_joatu_membership_request, creator: request_person, status: 'open')
    end
    let(:membership_offer) do
      create(:better_together_joatu_offer, creator: offer_person, privacy: 'community',
                                           categories: [membership.categories.first])
    end

    it 'never matches them against offers' do
      expect(membership).to be_status_open
      expect(BetterTogether::Joatu::Matchmaker.match(membership_offer)).not_to include(membership)
      expect(BetterTogether::Joatu::Matchmaker.match(membership)).to be_empty
    end
  end

  describe '.visible_to?' do
    let(:described_matchmaker) { BetterTogether::Joatu::Matchmaker }

    # A manager must see a private answer to their own post, as any other member does.
    it 'lets a platform manager open a private response to their own post' do
      manager = BetterTogether::User.find_by(email: 'manager@example.test') ||
                create(:better_together_user, :confirmed, :platform_steward, email: 'manager@example.test')
      own_offer = create(:better_together_joatu_offer, creator: manager.person)
      answer = request('private')
      BetterTogether::Joatu::ResponseLink.create!(source: own_offer, response: answer, creator: request_person)

      expect(described_matchmaker.visible_to?(answer, manager)).to be(true)
      expect(BetterTogether::Joatu::RequestPolicy.new(manager, answer).update?).to be(false)
    end

    it 'judges a recipient without the acting credential community limit' do
      shared = offer('community')

      Current.set(credential_community: create(:better_together_community)) do
        expect(described_matchmaker.visible_to?(shared, request_person.user)).to be(true)
      end
    end
  end

  describe 'blocks and limited roles' do
    let(:matchmaker) { BetterTogether::Joatu::Matchmaker }

    it 'hides a post across a block a manager made, whom the manager scope would not filter' do
      manager = BetterTogether::User.find_by(email: 'manager@example.test') ||
                create(:better_together_user, :confirmed, :platform_steward, email: 'manager@example.test')
      shared = request('community')
      BetterTogether::PersonBlock.create!(blocker: manager.person, blocked: request_person)

      expect(matchmaker.visible_to?(shared, manager)).to be(false)
    end

    it 'leaves matches across the viewer own blocks out of another person\'s list' do
      manager = BetterTogether::User.find_by(email: 'manager@example.test') ||
                create(:better_together_user, :confirmed, :platform_steward, email: 'manager@example.test')
      shared = request('community')
      BetterTogether::PersonBlock.create!(blocker: manager.person, blocked: request_person)

      expect(matchmaker.visible_matches(offer('community'), manager)).not_to include(shared)
    end

    it 'never lists a connection request for someone who only manages Joatu' do
      viewer = offer_person.user
      allow(viewer).to receive(:permitted_to?) { |permission, *| permission.to_s == 'manage_joatu' }
      connection = create(:better_together_joatu_connection_request, creator: request_person, privacy: 'community')
      own_offer = create(:better_together_joatu_offer, creator: offer_person, categories: [connection.categories.first],
                                                       target: connection.target)

      expect(matchmaker.visible_matches(own_offer, viewer)).not_to include(connection)
    end
  end

  describe '.visible_matches' do
    it 'hides a private request from the offer owner' do
      private_request = request('private')
      community_offer = offer('community')

      visible = BetterTogether::Joatu::Matchmaker.visible_matches(community_offer, offer_person.user)

      expect(visible).not_to include(private_request)
    end

    it 'shows the request owner the community offer' do
      private_request = request('private')
      community_offer = offer('community')

      visible = BetterTogether::Joatu::Matchmaker.visible_matches(private_request, request_person.user)

      expect(visible).to include(community_offer)
    end

    it 'shows a signed-out visitor nothing that is not public' do
      community_offer = offer('community')
      request('community')

      expect(BetterTogether::Joatu::Matchmaker.visible_matches(community_offer, nil)).to be_empty
    end
  end
end
