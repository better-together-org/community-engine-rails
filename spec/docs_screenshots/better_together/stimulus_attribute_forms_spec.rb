# frozen_string_literal: true

require 'rails_helper'

# Forms whose controllers start seeing their targets once the attributes are written literally.
RSpec.describe 'Stimulus attribute form screenshots', :docs_screenshot, :js,
               :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let!(:host_platform) { configure_host_platform }
  let!(:robot) { create(:robot, platform: host_platform, name: 'Helper Robot') }
  let!(:area) { create(:better_together_navigation_area, platform: host_platform) }

  def metadata_for(flow)
    { locale:, role: 'platform_manager', feature_set: 'stimulus_attributes', flow:,
      source_spec: self.class.metadata[:file_path] }
  end

  it 'captures the contributor type switched to robot' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'post_form_robot_contributor', metadata: metadata_for(:stimulus_attributes),
                                     callouts: [{ selector: 'select[name$="[author_id]"]', title: 'Contributor',
                                                  bullets: ['Choosing Robot now lists this platform’s robots.'] }]
    ) do
      capybara_login_as_platform_manager
      visit better_together.new_post_path(locale:)
      click_button 'Add contributor' unless page.has_css?('.nested-fields', visible: :all, wait: 2)
      within(first('.nested-fields', visible: :all)) do
        find('input[type=radio][value="BetterTogether::Robot"]', visible: :all).execute_script('this.click()')
      end
      select robot.name, from: find('select[name$="[author_id]"]', match: :first)[:id]
      scroll_to(find('select[name$="[author_id]"]', match: :first), align: :center)
      expect(page).to have_select(find('select[name$="[author_id]"]', match: :first)[:id], selected: /Helper Robot/)
    end
  end

  it 'captures the navigation item form' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'navigation_item_form_privacy', metadata: metadata_for(:stimulus_attributes),
                                      callouts: [{ selector: '#navigation_item_privacy + .ss-main', title: 'Privacy',
                                                   bullets: ['Permission settings show for private items only.'] }]
    ) do
      capybara_login_as_platform_manager
      visit better_together.new_navigation_area_navigation_item_path(area, locale:)
      page.execute_script("document.getElementById('navigation_item_privacy').scrollIntoView({ block: 'center' })")
      expect(page).to have_css('#navigation_item_privacy', visible: :all)
    end
  end
end
