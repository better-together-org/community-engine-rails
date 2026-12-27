# frozen_string_literal: true

require 'rails_helper'

# Rails dasherizes keys inside `data:` hashes, so a `better_together--x` controller never sees them.
RSpec.describe 'Stimulus data attributes', :as_platform_manager, :js, retry: 0 do
  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }

  def choose_value(id, value)
    page.execute_script(<<~JS, id, value)
      const select = document.getElementById(arguments[0]);
      select.value = arguments[1];
      select.dispatchEvent(new Event('change', { bubbles: true }));
    JS
  end

  it 'switches the contributor list when the contributor type changes' do
    robot = create(:robot, platform:, name: 'Helper Robot')
    visit better_together.new_post_path(locale:)
    click_button 'Add contributor' if page.has_no_css?('.nested-fields', visible: :all, wait: 2)

    within(first('.nested-fields', visible: :all)) do
      find('input[type=radio][value="BetterTogether::Robot"]', visible: :all).execute_script('this.click()')
      expect(page).to have_css('select[name*="author_id"] option', text: robot.name, visible: :all)
    end
  end

  it 'keeps the visibility strategy for private navigation items only' do
    area = create(:better_together_navigation_area, platform:)
    visit better_together.new_navigation_area_navigation_item_path(area, locale:)
    strategy = '[data-show-if-control_navigation_item_privacy]'

    choose_value('navigation_item_privacy', 'public')
    expect(page).to have_css(strategy, visible: :hidden)
    choose_value('navigation_item_privacy', 'private')
    expect(page).to have_css(strategy, visible: :visible)
  end

  it 'marks a language tab as translated once its field has text' do
    visit better_together.new_post_path(locale:)
    tab = find('button[id^="title_fr_"]')
    expect(tab[:class]).not_to include('text-success')

    tab.click
    fill_in 'post[title_fr]', with: 'Bonjour'
    expect(page).to have_css('button[id^="title_fr_"].text-success')
  end
end
