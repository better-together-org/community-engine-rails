# frozen_string_literal: true

require 'rails_helper'

# GV3: anyone who can see the body sees who sat on the board after each annual meeting they can see.
RSpec.describe 'Past boards on the Board tab', :no_auth, :skip_host_setup do
  let(:platform) { configure_host_platform.tap { |host| host.update!(privacy: 'public') } }
  let(:board) do
    community = create(:better_together_community, privacy: 'public', platform:)
    community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
  end
  let(:page_html) { Nokogiri::HTML(response.body) }

  before { BetterTogether::AccessControlBuilder.seed_data(platform:) }

  def seat(name, listed: true, **term)
    membership = create(:better_together_person_community_membership,
                        joinable: board, member: create(:better_together_person, name:),
                        role: BetterTogether::Role.find_default('governing_body_director', platform:), **term)
    create(:better_together_governance_mandate, membership:, listed:)
  end

  def meeting(year, kind: 'annual', privacy: 'public', status: 'confirmed', **attributes)
    event = create(:better_together_event, platform:, privacy:, status:, starts_at: Time.utc(year, 3, 8, 18),
                                           ends_at: Time.utc(year, 3, 8, 20))
    create(:better_together_governance_meeting, body: board, event:, kind:, attendance_count: 41, **attributes)
  end

  def show_board = get(better_together.community_path(board, locale: I18n.default_locale))

  def past(year) = page_html.at_css("#board-after-#{year}-03-08")

  it 'lists who sat on the board after each annual meeting, newest first', :aggregate_failures do
    seat('Early Director', status: 'ended', starts_at: Time.utc(2022, 3, 8, 12), ends_at: Time.utc(2023, 3, 1, 12))
    seat('Later Director', starts_at: Time.utc(2023, 3, 8, 12))
    meeting(2022)
    meeting(2024)

    show_board

    expect(page_html.css('.board-past-year').map { |node| node['id'] })
      .to eq(%w[board-after-2024-03-08 board-after-2022-03-08])
    expect(past(2024).text).to include('Later Director')
    expect(past(2024).text).not_to include('Early Director')
    expect(past(2022).text).to include('Early Director')
    expect(past(2022).text).not_to include('Later Director', '41')
  end

  it 'uses no date from a meeting whose event the visitor cannot see' do
    seat('Later Director', starts_at: Time.utc(2020, 3, 8, 12))
    meeting(2024, privacy: 'private')

    show_board

    expect(page_html.at_css('#board-past')).to be_nil
  end

  it 'leaves out people who are not listed, and meetings that are not annual', :aggregate_failures do
    seat('Listed Director', starts_at: Time.utc(2020, 3, 8, 12))
    seat('Unlisted Director', listed: false, starts_at: Time.utc(2020, 3, 8, 12))
    meeting(2023, kind: 'board')
    meeting(2024)

    show_board

    expect(page_html.css('.board-past-year').size).to eq(1)
    expect(past(2024).text).to include('Listed Director')
    expect(past(2024).text).not_to include('Unlisted Director')
  end

  it 'reads the roster at the end of the UTC day, even far east of UTC' do
    platform.update!(time_zone: 'Pacific/Kiritimati')
    seat('Incoming Director', starts_at: Time.utc(2024, 3, 8, 12))
    meeting(2024)

    show_board

    expect(past(2024)&.text).to include('Incoming Director')
  end

  it 'skips a meeting whose event is a draft' do
    seat('Later Director', starts_at: Time.utc(2020, 3, 8, 12))
    meeting(2024, status: 'draft')

    show_board

    expect(page_html.at_css('#board-past')).to be_nil
  end

  it "uses no date that differs from the visible event's date" do
    seat('Later Director', starts_at: Time.utc(2020, 3, 8, 12))
    meeting(2024, held_on: Date.new(2022, 6, 1))

    show_board

    expect(page_html.at_css('#board-past')).to be_nil
  end
end
