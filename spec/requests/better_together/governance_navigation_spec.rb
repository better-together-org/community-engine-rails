# frozen_string_literal: true

require 'rails_helper'

# GV3: whoever may see a board can get to it without knowing its address.
RSpec.describe 'Navigation to a governing body', :no_auth, :skip_host_setup do
  let(:platform) { configure_host_platform.tap { |host| host.update!(privacy: 'public') } }
  let(:board) { governing_body('public', 'Open Board') }
  let(:locale) { I18n.default_locale }

  def governing_body(privacy, name)
    create(:better_together_community, privacy:, platform:, name:)
      .becomes!(BetterTogether::GoverningBody).tap(&:save!)
  end

  def footer_links
    Nokogiri::HTML(response.body).css('#footer-governing-bodies a').map { |link| [link.text.strip, link['href']] }
  end

  def visit_home = get(better_together.communities_path(locale:))

  before do
    BetterTogether::AccessControlBuilder.seed_data(platform:)
    board
    governing_body('private', 'Closed Board')
  end

  it 'links a visitor to the public board only', :aggregate_failures do
    visit_home

    # Other examples' data can linger in the test database, so only these two bodies are asserted on.
    expect(footer_links).to include(['Open Board', better_together.community_path(board, locale:, anchor: 'board')])
    expect(footer_links.map(&:first)).not_to include('Closed Board')
  end

  it 'also links a member of a private board to it' do
    member = find_or_create_test_user('member@example.test', 'SecureTest123!@#', :user)
    create(:better_together_person_community_membership,
           joinable: BetterTogether::GoverningBody.i18n.find_by!(name: 'Closed Board'), member: member.person,
           role: BetterTogether::Role.find_default('governing_body_director', platform:))
    login('member@example.test', 'SecureTest123!@#')
    visit_home

    expect(footer_links.map(&:first)).to include('Open Board', 'Closed Board')
  end

  it 'lists the board in the communities index' do
    visit_home

    expect(Nokogiri::HTML(response.body).css('.community-column, .entity-column').text).to include('Open Board')
  end

  it 'names the offices of a new platform in every locale' do
    # A platform made here, so no roles planted earlier are reused.
    fresh = create(:better_together_platform)
    BetterTogether::AccessControlBuilder.seed_data(platform: fresh)
    role = BetterTogether::Role.for_platform(fresh).find_by!(identifier: 'governing_body_president')

    expect(%i[es fr uk].map { |l| Mobility.with_locale(l) { role.name(fallback: false) } })
      .to eq(%w[Presidencia Présidence Президент])
  end

  it 'explains an end date before the start date in every locale', :aggregate_failures do
    %i[en es fr uk].each do |l|
      I18n.with_locale(l) do
        term = BetterTogether::PersonCommunityMembership.new(starts_at: Time.current, ends_at: 1.day.ago)
        term.valid?

        expect(term.errors.full_messages_for(:ends_at).join).not_to match(/translation missing|after_starts_at|Ends at after/i)
        expect(term.errors[:ends_at]).to eq([I18n.t('errors.messages.after_starts_at', raise: true)])
      end
    end
  end
end
