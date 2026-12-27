# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Board service on a profile', :skip_host_setup do
  let(:platform) { configure_host_platform.tap { |record| record.update!(privacy: 'public') } }
  let(:board) do
    community = create(:better_together_community, privacy: 'public', platform:)
    community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
  end
  let(:person) { create(:better_together_person, privacy: 'public') }
  let(:page_html) { Nokogiri::HTML(response.body) }

  before { BetterTogether::AccessControlBuilder.seed_data(platform:) }

  def term(listed:, on: board, **attributes)
    membership = create(:better_together_person_community_membership,
                        joinable: on, member: person,
                        role: BetterTogether::Role.find_default('governing_body_director', platform:), **attributes)
    create(:better_together_governance_mandate, membership:, listed:)
    membership
  end

  def row(membership) = page_html.at_css("#person-service-table ##{ActionView::RecordIdentifier.dom_id(membership, :service)}")

  def show_profile = get(better_together.person_path(person, locale: I18n.default_locale))

  it 'shows visitors the listed current and past terms only', :aggregate_failures do
    past = term(listed: true, status: 'ended', starts_at: 3.years.ago, ends_at: 2.years.ago)
    current = term(listed: true)
    other = create(:better_together_community, privacy: 'public', platform:)
    hidden = term(listed: false, on: other.becomes!(BetterTogether::GoverningBody).tap(&:save!))
    show_profile

    expect(row(current)).to be_present
    expect(row(past)).to be_present
    expect(row(hidden)).to be_nil
  end

  it 'leaves out terms on a body the visitor cannot see' do
    term(listed: true)
    board.update!(privacy: 'private')
    show_profile

    expect(page_html.at_css('#service-tab')).to be_nil
  end

  it 'names a body the holder can no longer open without linking to it', :aggregate_failures do
    user = find_or_create_test_user('former@example.test', 'SecureTest123!@#', :user)
    membership = create(:better_together_person_community_membership,
                        joinable: board, member: user.person, status: 'ended',
                        starts_at: 3.years.ago, ends_at: 1.year.ago,
                        role: BetterTogether::Role.find_default('governing_body_director', platform:))
    create(:better_together_governance_mandate, membership:, listed: true)
    board.update!(privacy: 'private')
    login('former@example.test', 'SecureTest123!@#')
    get better_together.person_path(user.person, locale: I18n.default_locale)

    expect(row(membership).text).to include(board.name)
    expect(row(membership).at_css('.service-body-name a')).to be_nil
  end

  it 'shows holders their own unlisted term', :aggregate_failures do
    user = find_or_create_test_user('holder@example.test', 'SecureTest123!@#', :user)
    membership = create(:better_together_person_community_membership,
                        joinable: board, member: user.person,
                        role: BetterTogether::Role.find_default('governing_body_director', platform:))
    create(:better_together_governance_mandate, membership:, listed: false)
    login('holder@example.test', 'SecureTest123!@#')
    get better_together.person_path(user.person, locale: I18n.default_locale)

    expect(row(membership)).to be_present
    expect(row(membership).at_css('.service-unlisted-badge')).to be_present
  end
end
