# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Board tab on a narrow screen', :js, :no_auth, :skip_host_setup do
  let(:platform) { configure_host_platform.tap { |host| host.update!(privacy: 'public') } }
  let(:board) do
    create(:better_together_community, privacy: 'public', platform:, name: 'Open Board')
      .becomes!(BetterTogether::GoverningBody).tap(&:save!)
  end

  before do
    BetterTogether::AccessControlBuilder.seed_data(platform:)
    keeper = find_or_create_test_user('keeper@example.test', 'SecureTest123!@#', :user)
    create(:better_together_person_community_membership,
           joinable: board, member: keeper.person,
           role: BetterTogether::Role.find_default('governing_body_records_keeper', platform:))
    membership = create(:better_together_person_community_membership,
                        joinable: board, member: create(:better_together_person, privacy: 'public'),
                        role: BetterTogether::Role.find_default('governing_body_president', platform:))
    create(:better_together_governance_mandate, membership:, listed: true)
    capybara_sign_in_user('keeper@example.test', 'SecureTest123!@#')
  end

  it 'does not scroll the page sideways at 360px' do
    page.driver.browser.execute_cdp('Emulation.setDeviceMetricsOverride',
                                    width: 360, height: 780, deviceScaleFactor: 1, mobile: true)
    visit better_together.community_path(board, locale: :uk)
    find('#board-tab').click
    expect(page).to have_css('#board.active #board-current-table .visually-hidden', visible: :all)

    overflow = page.evaluate_script('document.documentElement.scrollWidth - document.documentElement.clientWidth')
    expect(overflow).to be <= 0
    expect(page).to be_axe_clean.within('#footer-governing-bodies').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  ensure
    page.driver.browser.execute_cdp('Emulation.clearDeviceMetricsOverride')
  end
end
