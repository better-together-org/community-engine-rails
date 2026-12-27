# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Support::NavigationInstaller, :no_auth do
  let(:platform) { BetterTogether::Platform.find_by!(host: true) }
  let(:footer) { area('platform-footer') }
  let(:host_nav) { area('platform-host') }

  def area(identifier)
    BetterTogether::NavigationArea.find_by(identifier:, platform:) ||
      create(:better_together_navigation_area, identifier:, platform:)
  end

  def links(area, identifier)
    area.navigation_items.where(identifier:)
  end

  before do
    Current.platform = platform
    links(footer, 'get-support').destroy_all
    links(host_nav, 'support-queue').destroy_all
    host_nav.navigation_items.find_by(identifier: 'host-nav') ||
      create(:better_together_navigation_item, navigation_area: host_nav, identifier: 'host-nav', item_type: 'dropdown')
  end

  after { Current.platform = nil }

  it 'adds the footer link for everyone and the queue link for support staff only, once' do
    2.times { described_class.call(platform) }

    expect(links(footer, 'get-support').sole).to have_attributes(route_name: 'support_url', privacy: 'public')
    expect(links(host_nav, 'support-queue').sole)
      .to have_attributes(visibility_strategy: 'permission', permission_identifier: 'manage_platform_support')
    expect(Mobility.with_locale(:fr) { links(footer, 'get-support').sole.title }).to eq('Obtenir de l’aide')
  end

  it 'leaves what a steward changed' do
    described_class.call(platform)
    links(footer, 'get-support').sole.update!(visible: false, title: 'Help desk')

    described_class.call(platform)

    expect(links(footer, 'get-support').sole).to have_attributes(visible: false, title: 'Help desk')
  end

  it 'does not add a second link when a steward moved the first elsewhere' do
    described_class.call(platform)
    elsewhere = create(:better_together_navigation_area, platform:)
    links(footer, 'get-support').sole.update!(navigation_area: elsewhere)

    expect { described_class.call(platform) }.not_to change(BetterTogether::NavigationItem, :count)
  end
end
