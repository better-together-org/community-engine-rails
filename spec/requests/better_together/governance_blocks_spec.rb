# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Governance blocks on a page', :skip_host_setup do
  let(:platform) { configure_host_platform.tap { |record| record.update!(privacy: 'public') } }
  let(:board) do
    community = create(:better_together_community, privacy: 'public', platform:)
    community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
  end

  before { BetterTogether::AccessControlBuilder.seed_data(platform:) }

  def seat(name, office, listed: true, privacy: 'public', **attributes)
    membership = create(:better_together_person_community_membership,
                        joinable: board, member: create(:better_together_person, name:, privacy:),
                        role: BetterTogether::Role.find_default(office, platform:),
                        starts_at: Time.utc(2024, 3, 1, 12), **attributes)
    create(:better_together_governance_mandate, membership:, listed:)
  end

  def show(block)
    page = create(:better_together_page, privacy: 'public', published_at: 1.day.ago)
    page.page_blocks.create!(block:, position: 0)
    get better_together.render_page_path(page.slug, locale: I18n.default_locale)
  end

  def page_html = Nokogiri::HTML(response.body)

  def roster(**attributes)
    BetterTogether::Content::GovernanceRosterBlock.create!(privacy: 'public', body_id: board.id, **attributes)
  end

  def names(list = '.governance-roster') = page_html.css("#{list} .governance-holder-name").map { |node| node.text.strip }

  it 'lists current listed holders, and links only profiles the viewer may open', :aggregate_failures do
    seat('Ada Penney', 'governing_body_president')
    seat('Ben Osmond', 'governing_body_director', privacy: 'private')
    seat('Hidden Person', 'governing_body_director', listed: false)
    seat('Past Person', 'governing_body_secretary', status: 'ended', ends_at: Time.utc(2025, 3, 1, 12))
    show(roster)

    expect(names).to contain_exactly('Ada Penney', 'Ben Osmond')
    expect(page_html.css('.governance-holder-name a').map { |link| link.text.strip }).to eq(['Ada Penney'])
    expect(response.body).not_to include('Hidden Person', 'Past Person')
  end

  it 'shows past terms when asked, and the board as of a past date', :aggregate_failures do
    seat('Past Person', 'governing_body_secretary', status: 'ended', ends_at: Time.utc(2025, 3, 1, 12))
    show(roster(show_past: 'true'))
    expect(names('.governance-former')).to eq(['Past Person'])

    show(roster(as_of: '2024-06-01'))
    expect(names).to eq(['Past Person'])
  end

  it 'names each office, its holder, and says when it is vacant or not listed', :aggregate_failures do
    seat('Ada Penney', 'governing_body_president')
    seat('Hidden Person', 'governing_body_treasurer', listed: false)
    show(BetterTogether::Content::GovernanceOfficesBlock.create!(privacy: 'public', body_id: board.id))
    holders = page_html.css('.governance-offices dt').map do |term|
      [term.text.strip, term.next_element.css('.governance-office-holders').text.strip]
    end

    expect(holders.to_h).to include('President' => 'Ada Penney', 'Treasurer' => 'Not listed', 'Secretary' => 'Vacant')
    expect(response.body).not_to include('Hidden Person')
  end

  it 'shows nothing about a body the viewer may not see' do
    seat('Ada Penney', 'governing_body_president')
    board.update_columns(privacy: 'private')
    show(roster)

    expect(response.body).not_to include('Ada Penney')
  end

  it 'changes its cache stamp whenever what it shows would change', :aggregate_failures do
    helper = Class.new(ActionView::Base) do
      include BetterTogether::Content::GovernanceBlocksHelper

      attr_accessor :viewer_sees

      def current_user = nil
      def policy_scope(model) = model.where(privacy: 'public')
      def policy(_person) = Struct.new(:show?).new(viewer_sees)
    end.new(ActionView::LookupContext.new([]), {}, nil)
    helper.viewer_sees = true
    block = BetterTogether::Content::GovernanceOfficesBlock.create!(privacy: 'public', body_id: board.id)
    stamp = -> { helper.governance_block_fingerprint(block) }
    seat('Ada Penney', 'governing_body_president')
    before = stamp.call

    seat('Hidden Person', 'governing_body_treasurer', listed: false)
    expect(stamp.call).not_to eq(before)

    listed = stamp.call
    helper.viewer_sees = false
    expect(stamp.call).not_to eq(listed)

    seen = stamp.call
    board.update_columns(privacy: 'private')
    expect(stamp.call).not_to eq(seen)
  end

  it "names only a body on the block's own platform" do
    elsewhere = create(:better_together_community, platform: create(:better_together_platform))
    other = elsewhere.becomes!(BetterTogether::GoverningBody).tap(&:save!)

    expect(roster(body_id: other.id).body).to be_nil
  end

  it 'rebuilds when a holder is no longer listed', :aggregate_failures do
    mandate = seat('Ada Penney', 'governing_body_president')
    block = roster
    show(block)
    path = response.request.path
    expect(names).to eq(['Ada Penney'])

    mandate.update!(listed: false)
    get path
    expect(names).to be_empty
  end
end
